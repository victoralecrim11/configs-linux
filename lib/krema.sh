#!/usr/bin/env bash
# Resolve a dock Krema no backend de pacotes e configura a fonte compatível, preservando os
# controles de segurança.
# Instalacao do Krema: Ubuntu 26.04 PPA ou Debian 13 OBS (repos oficiais do projeto).
# Instala Krema pela fonte ou pacote apropriado à distro sem assumir suporte universal.
install_krema() {
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v krema >/dev/null 2>&1; then
    info "Krema ja instalado; instalacao ignorada."
    return 0
  fi
  require_kde_wayland_session
  if [[ "$(package_family)" == apt ]]; then apt_update; fi
  if package_pick krema >/dev/null; then
    package_install_safe "Dock Krema" krema
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    command -v krema >/dev/null && return 0
  fi
  # So usar feeds externos previamente homologados; nunca misturar releases.
  case "$DISTRO_BACKEND" in
    ubuntu) [[ "$DISTRO_VERSION" =~ ^26\.04(\.|$) ]] || { warn "PPA Krema nao validado nesta versao."; return 0; } ;;
    debian) [[ "$DISTRO_VERSION" =~ ^13(\.|$) ]] || { warn "OBS Krema nao validado nesta versao."; return 0; } ;;
    cachyos) ;;
    pacman)
      # Confere se a dependência/componente já existe antes de escolher a próxima ação.
      if ! command -v paru >/dev/null && ! command -v yay >/dev/null; then warn "Krema sem helper AUR; painel nativo preservado."; return 0; fi ;;
    *) warn "Krema indisponivel neste backend; painel nativo preservado."; return 0 ;;
  esac
  if [[ "$(package_family)" != pacman ]]; then
    # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
    confirm "Adicionar o repositorio de terceiros do Krema para $DISTRO_NAME?" ||
      { warn "Krema nao autorizado; painel nativo preservado."; return 0; }
  fi

  # Seleciona a implementação aplicável ao valor de "$DISTRO_BACKEND"; os demais casos seguem os
  # seus próprios caminhos.
  case "$DISTRO_BACKEND" in
    cachyos|pacman)
      # Krema no Arch e distribuido via AUR. Nunca executar como root.
      aur_install_confirmed krema
      # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
      # seguinte.
      command -v krema >/dev/null 2>&1 ||
        die "Krema AUR nao foi instalado corretamente."
      info "Krema instalado via AUR."
      return 0
      ;;
    ubuntu)
      apt_install_safe "Repositorio PPA" software-properties-common ca-certificates
      # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
      # seguinte.
      require_cmd add-apt-repository
      if ! grep -RqsE 'isac322/krema|isac322-ubuntu-krema' /etc/apt/sources.list.d/ 2>/dev/null; then
        sudo add-apt-repository -y ppa:isac322/krema ||
          die "Nao foi possivel adicionar o PPA oficial do projeto Krema."
      fi
      APT_UPDATED=0
      ;;
    debian)
      # Use permissao 0644: install.sh opera com umask 077. "sudo tee"
      # criava krema-obs.list com 0600; o APT do usuario nao via o pacote.
      local source_file="/etc/apt/sources.list.d/krema-obs.list"
      local src_url="https://download.opensuse.org/repositories/home:/isac322/Debian_13/"
      local key_file="/usr/share/keyrings/krema-obs.gpg"
      # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
      if [[ -e "$source_file" || -L "$source_file" ]]; then
        [[ -f "$source_file" && ! -L "$source_file" ]] ||
          die "Fonte Krema OBS nao e arquivo regular: $source_file"
        sudo chmod 0644 "$source_file" ||
          die "Falha ao corrigir permissoes da fonte OBS Krema."
        grep -Fqx "deb [signed-by=$key_file] $src_url /" "$source_file" ||
          die "Conteudo inesperado em $source_file; corrija manualmente antes de prosseguir."
        [[ -s "$key_file" && -r "$key_file" ]] ||
          die "Chave OBS Krema ausente ou ilegivel: $key_file"
        info "Fonte OBS Krema existente; permissao verificada (0644)."
      # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
      # ocorreu.
      elif sudo grep -RqsE 'home:/isac322/Debian_13|home:isac322/Debian_13' /etc/apt/sources.list.d/ 2>/dev/null; then
        info "Repositorio OBS Krema configurado por outra fonte APT."
      else
        apt_install_safe "Ferramentas para repositorio OBS" curl gnupg ca-certificates
        local tmpdir key_url
        # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
        tmpdir="$(mktemp -d)"
        key_url="https://download.opensuse.org/repositories/home:isac322/Debian_13/Release.key"
        # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
        curl --fail --show-error --location --retry 2 "$key_url" -o "$tmpdir/Release.key" ||
          { rm -rf -- "$tmpdir"; die "Falha ao baixar chave do OBS Krema."; }
        gpg --batch --yes --dearmor -o "$tmpdir/krema.gpg" "$tmpdir/Release.key" ||
          { rm -rf -- "$tmpdir"; die "Chave do Krema invalida."; }
        # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
        sudo install -m 0644 "$tmpdir/krema.gpg" "$key_file" ||
          { rm -rf -- "$tmpdir"; die "Falha ao instalar chave do OBS Krema."; }
        printf 'deb [signed-by=%s] %s /\n' "$key_file" "$src_url" > "$tmpdir/krema-obs.list"
        # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
        sudo install -m 0644 "$tmpdir/krema-obs.list" "$source_file" ||
          { rm -rf -- "$tmpdir"; die "Nao foi possivel configurar fonte Krema OBS."; }
        # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de
        # destino acima.
        rm -rf -- "$tmpdir"
        info "Fonte OBS Krema criada com permissoes 0644."
      fi
      [[ -r "$source_file" || ! -e "$source_file" ]] ||
        die "Fonte OBS inacessivel para o usuario: $source_file"
      APT_UPDATED=0
      ;;
    *) die "Krema sem suporte para o backend $DISTRO_BACKEND." ;;
  esac

  package_install_safe "Dock Krema" krema
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v krema >/dev/null 2>&1 ||
    { warn "Pacote Krema indisponivel ou nao instalado; painel KDE original preservado."; return 0; }
  info "Krema instalado."
}
