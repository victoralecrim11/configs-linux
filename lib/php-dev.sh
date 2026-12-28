#!/usr/bin/env bash
# Resolve PHP CLI, Composer e extensões opcionais da stack nativa para desenvolvimento Laravel.
# Catalogo nativo por distro, compartilhado por instalacao e inventario.
# Lista pacotes PHP e Composer equivalentes à distribuição.
php_dev_packages() {
  # Seleciona a implementação aplicável ao valor de "${DISTRO_BACKEND:-}"; os demais casos seguem os
  # seus próprios caminhos.
  case "${DISTRO_BACKEND:-}" in
    cachyos|pacman) printf '%s\n' php php-gd php-pgsql php-sqlite composer git unzip ;;
    fedora|dnf) printf '%s\n' php-cli php-common php-mbstring php-xml php-bcmath php-intl php-gd php-pecl-zip php-pdo php-mysqlnd php-pgsql php-sodium composer git unzip ;;
    zypper) printf '%s\n' php8 php8-cli php8-mbstring php8-ctype php8-dom php8-curl php8-bcmath php8-intl php8-gd php8-zip php8-mysql php8-pgsql php8-sqlite composer git unzip ;;
    *) printf '%s\n' php-cli php-mbstring php-xml php-curl php-bcmath php-intl php-gd php-zip php-mysql php-pgsql php-sqlite3 composer git unzip ;;
  esac
}

# Lista extensões PHP requeridas pelo módulo de stack nativa.
php_dev_extensions() {
  printf '%s\n' ctype curl dom fileinfo filter hash mbstring openssl pcre PDO session tokenizer xml bcmath intl gd zip pdo_mysql pdo_pgsql pdo_sqlite mysqli
}

# Compara as extensões carregadas pelo PHP com o esperado.
php_dev_missing() {
  local modules ext
  modules="$(php -m 2>/dev/null)" || { printf '%s\n' php-executavel; return 0; }
  # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
  while IFS= read -r ext; do
    grep -Fxiq "$ext" <<< "$modules" || printf '%s\n' "php-ext-$ext"
  done < <(php_dev_extensions)
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v composer >/dev/null || printf '%s\n' composer-executavel
  return 0
}

# Arch distribui varias extensoes como .so desativadas por padrao.
# Nao altera php.ini nem sobrescreve arquivos do usuario.
# Ativa extensões disponíveis no Arch sem substituir configurações não gerenciadas.
php_dev_enable_arch() {
  local modules ext dir missing=() ini scan
  modules="$(/usr/bin/php -m)" || die "Falha ao consultar PHP do sistema."
  scan="$(/usr/bin/php --ini | sed -n 's/^Scan for additional .ini files in: *//p')"
  [[ "$scan" == /etc/php/conf.d ]] || { warn "Diretorio ini PHP personalizado; habilite extensoes manualmente."; return 0; }
  dir="$(/usr/bin/php -r 'echo ini_get("extension_dir");')"
  # Percorre os itens disponíveis, usando ext como o elemento corrente de cada iteração.
  for ext in bcmath curl intl gd zip mysqli pdo_mysql pgsql pdo_pgsql sqlite3 pdo_sqlite; do
    # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
    if ! grep -Fxiq "$ext" <<< "$modules" && [[ -f "$dir/$ext.so" ]]; then
      missing+=("$ext")
    fi
  done
  (( ${#missing[@]} )) || return 0
  ini=/etc/php/conf.d/90-configs-linux-dev.ini
  # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
  if [[ -e "$ini" || -L "$ini" ]]; then
    warn "Arquivo $ini existente; preservado. Confira extensoes faltantes manualmente."
    return 0
  fi
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Habilitar extensoes PHP faltantes em $ini?" || return 0
  { printf '%s\n' '; Gerenciado por configs-linux'; printf 'extension=%s\n' "${missing[@]}"; } |
    sudo tee "$ini" >/dev/null || die "Falha ao habilitar extensoes PHP."
}

# Instala e verifica PHP/Composer e extensões Laravel quando o módulo está selecionado.
setup_php_dev() {
  local -a packages
  local missing
  # Carrega a saída da consulta em array para preservar um item por linha.
  mapfile -t packages < <(php_dev_packages)
  package_install_optional "PHP e Composer" "${packages[@]}"
  if [[ "$(package_family)" == pacman ]] && [[ -x /usr/bin/php ]]; then php_dev_enable_arch; fi
  missing="$(php_dev_missing)"
  if [[ -n "$missing" ]]; then warn "PHP incompleto: $missing"; else php --version; composer --version; fi
}
