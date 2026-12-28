#!/usr/bin/env bash
# Planeja e instala Chrome/Edge opcionais. Usa candidatos nativos ou feeds APT com chave verificada;
# mantém instalações existentes.
# Navegadores nativos opt-in; nao modifica navegador padrao, perfis ou sessoes.
# Mostra os navegadores explicitamente selecionados sem instalar nem adicionar fontes.
browser_plan() {
  (( ${WITH_CHROME:-0} )) && info "Opcional: Google Chrome (google-chrome-stable; AUR google-chrome)." || true
  (( ${WITH_EDGE:-0} )) && info "Opcional: Microsoft Edge (microsoft-edge-stable; AUR microsoft-edge-stable-bin)." || true
  if (( ${WITH_CHROME:-0} || ${WITH_EDGE:-0} )); then
    info "Navegadores: APT oficial assinado, Pacman/AUR autorizado ou RPM dos repositorios configurados. Firefox e padrao preservados."
  fi
}
# Seleciona o pacote, endereço do feed e parâmetros APT do navegador solicitado.
browser_apt_details() {
  # Seleciona a implementação aplicável ao valor de "$1"; os demais casos seguem os seus próprios
  # caminhos.
  case "$1" in
    google-chrome-stable) printf '%s\n' 'https://dl.google.com/linux/chrome/deb/' 'https://dl.google.com/linux/linux_signing_key.pub' 'EB4C1BFD4F042F6DDDCCEC917721F63BD38B4796' ;;
    microsoft-edge-stable) printf '%s\n' 'https://packages.microsoft.com/repos/edge/' 'https://packages.microsoft.com/keys/microsoft.asc' 'BC528686B50D79E339D3721CEB3E94ADBE1229CF' 'https://packages.microsoft.com/keys/microsoft-2025.asc' 'AA86F75E427A19DD33346403EE4D7792F748182B' ;;
    *) return 2 ;;
  esac
}
# Baixa a chave e compara sua identidade esperada antes de permitir o uso do repositório.
browser_import_pinned_key() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local home="$1" url="$2" fingerprint="$3" file="$4"
  # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
  curl --proto '=https' --proto-redir '=https' --fail --show-error --location --retry 2 "$url" -o "$file" || return 1
  gpg --batch --homedir "$home" --import "$file" >/dev/null 2>&1 || return 1
  gpg --batch --homedir "$home" --with-colons --fingerprint "$fingerprint" |
    awk -F: '$1=="fpr"{print $10}' | grep -Fxq "$fingerprint"
}
# The temporary APT index trusts only the pinned vendor keys. It downloads a .deb
# with the hash authenticated by the vendor's signed index. The official .deb
# registers its own update source if applicable, avoiding duplicated sources.
# Prepara somente a fonte APT necessária ao navegador e preserva configurações existentes.
browser_apt_bootstrap() (
  # Ativa as opções de tratamento de erro do Bash indicadas; preserve esta configuração ao alterar o
  # fluxo.
  set -e
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local pkg="$1" work arch file key uri i
  local -a details options packages
  arch="$(dpkg --print-architecture)"
  [[ "$arch" == amd64 ]] || { warn "$pkg: bootstrap oficial validado apenas para amd64; use repositorios configurados."; return 1; }
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Baixar $pkg pelo repositorio assinado oficial? O pacote do fornecedor pode configurar sua fonte de atualizacoes." || return 1
  package_install_safe "Ferramentas de verificacao de navegadores" curl gnupg ca-certificates || return 1
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  work="$(mktemp -d)"; trap 'rm -rf -- "$work"' EXIT
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  install -d -m 700 "$work/gnupg" "$work/lists" "$work/cache"
  # Carrega a saída da consulta em array para preservar um item por linha.
  mapfile -t details < <(browser_apt_details "$pkg")
  uri="${details[0]}"; key="$work/vendor.gpg"
  for (( i=1; i<${#details[@]}; i+=2 )); do
    browser_import_pinned_key "$work/gnupg" "${details[i]}" "${details[i+1]}" "$work/vendor-$i.asc" || { warn "Chave de $pkg nao corresponde ao fingerprint oficial."; return 1; }
    gpg --batch --homedir "$work/gnupg" --export "${details[i+1]}" >> "$key" || return 1
  done
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -s "$key" ]] || return 1
  printf 'deb [arch=%s signed-by=%s] %s stable main\n' "$arch" "$key" "$uri" > "$work/vendor.list"
  options=(-o "Dir::Etc::sourcelist=$work/vendor.list" -o Dir::Etc::sourceparts=- -o "Dir::State::lists=$work/lists" -o "Dir::Cache=$work/cache" -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache= -o Debug::NoLocking=1 -o APT::Update::Error-Mode=any -o Acquire::Retries=2)
  # Delega a operação ao gerenciador nativo; preserve as opções de validação e a política de não
  # remoção.
  apt-get "${options[@]}" update || return 1
  (cd "$work"; apt-get "${options[@]}" download "$pkg") || return 1
  # Carrega a saída da consulta em array para preservar um item por linha.
  mapfile -t packages < <(find "$work" -maxdepth 1 -type f -name '*.deb')
  [[ ${#packages[@]} -eq 1 ]] || { warn "Download inesperado: $pkg"; return 1; }
  file="${packages[0]}"
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$(dpkg-deb -f "$file" Package)" == "$pkg" && "$(dpkg-deb -f "$file" Architecture)" == "$arch" ]] || return 1
  # Use the configured distro repositories for dependencies, and never remove packages.
  LC_ALL=C apt-get --simulate --no-remove install "$file" || return 1
  profile_apt_install --no-remove install -y "$file" || return 1
)
# Instala um navegador solicitado usando a fonte segura adequada ao backend e verifica o resultado.
setup_browser() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local pkg="$1"
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if has_package "$pkg"; then info "Ja instalado: $pkg"; return 0; fi
  if [[ "$(package_family)" == apt ]]; then apt_update; fi
  if package_pick "$pkg" >/dev/null; then
    package_install_safe "Navegador $pkg" "$pkg"
  else
    # Seleciona a implementação aplicável ao valor de "$(package_family)"; os demais casos seguem os
    # seus próprios caminhos.
    case "$(package_family)" in
      apt) browser_apt_bootstrap "$pkg" || return 1 ;;
      pacman) aur_install_confirmed "$(package_resolve "$pkg")" || return 1 ;;
      dnf|zypper) warn "$pkg indisponivel nos repositorios RPM configurados. Adicione a fonte oficial do fornecedor ou instale o navegador nativo."; return 1 ;;
      *) return 1 ;;
    esac
  fi
  has_package "$pkg" || { warn "$pkg nao foi confirmado como instalado."; return 1; }
}
# Executa apenas os navegadores escolhidos por flags; não instala um segundo navegador
# implicitamente.
setup_requested_browsers() {
  local failures=0
  if (( ${WITH_CHROME:-0} )); then (setup_browser google-chrome-stable) || failures=1; fi
  if (( ${WITH_EDGE:-0} )); then (setup_browser microsoft-edge-stable) || failures=1; fi
  return "$failures"
}
