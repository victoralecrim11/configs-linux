#!/usr/bin/env bash
# Lê os dados do os-release sem executá-los e distingue família de pacotes, backend da distro e
# desktop ativo.
# /etc/os-release e dados, nunca execute seu conteudo. Fixtures nao consultam o host.
# Lê os dados de os-release e define DISTRO_ID, VERSION, NAME, FAMILY e BACKEND sem executar
# conteúdo externo.
detect_platform() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local release_file="${1:-/etc/os-release}"
  DISTRO_ID="" DISTRO_VERSION="" DISTRO_NAME="" DISTRO_CODENAME="" DISTRO_UBUNTU_CODENAME="" DISTRO_FAMILY=desconhecida DISTRO_BACKEND=""
  local ID="" ID_LIKE="" VERSION_ID="" PRETTY_NAME="" chave valor
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -r "$release_file" ]] || return 1
  # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
  while IFS='=' read -r chave valor || [[ -n "$chave" ]]; do
    valor="${valor#\"}"; valor="${valor%\"}"
    valor="${valor#\'}"; valor="${valor%\'}"
    # Seleciona a implementação aplicável ao valor de "$chave"; os demais casos seguem os seus
    # próprios caminhos.
    case "$chave" in
      ID) ID="$valor" ;;
      ID_LIKE) ID_LIKE="$valor" ;;
      VERSION_ID) VERSION_ID="$valor" ;;
      VERSION_CODENAME) DISTRO_CODENAME="$valor" ;;
      UBUNTU_CODENAME) DISTRO_UBUNTU_CODENAME="$valor" ;;
      PRETTY_NAME) PRETTY_NAME="$valor" ;;
    esac
  done < "$release_file"
  DISTRO_ID="${ID,,}"
  DISTRO_VERSION="$VERSION_ID"
  DISTRO_NAME="${PRETTY_NAME:-$DISTRO_ID $DISTRO_VERSION}"
  # Seleciona a implementação aplicável ao valor de "$DISTRO_ID"; os demais casos seguem os seus
  # próprios caminhos.
  case "$DISTRO_ID" in
    ubuntu|debian) DISTRO_FAMILY=apt; DISTRO_BACKEND="$DISTRO_ID" ;;
    linuxmint)
      DISTRO_FAMILY=apt
      if [[ " ${ID_LIKE,,} " == *" debian "* && " ${ID_LIKE,,} " != *" ubuntu "* ]]; then
        DISTRO_BACKEND=lmde
      else DISTRO_BACKEND=mint; fi ;;
    fedora) DISTRO_FAMILY=dnf; DISTRO_BACKEND=fedora ;;
    rhel|centos|rocky|almalinux|ol) DISTRO_FAMILY=dnf; DISTRO_BACKEND=dnf ;;
    cachyos) DISTRO_FAMILY=pacman; DISTRO_BACKEND=cachyos ;;
    arch|manjaro|endeavouros|garuda) DISTRO_FAMILY=pacman; DISTRO_BACKEND=pacman ;;
    opensuse*|sles|sled) DISTRO_FAMILY=zypper; DISTRO_BACKEND=zypper ;;
    *)
      # Seleciona a implementação aplicável ao valor de " ${ID_LIKE,,} "; os demais casos seguem os
      # seus próprios caminhos.
      case " ${ID_LIKE,,} " in
        *" debian "*|*" ubuntu "*) DISTRO_FAMILY=apt ;;
        *" fedora "*|*" rhel "*|*" centos "*) DISTRO_FAMILY=dnf ;;
        *" arch "*) DISTRO_FAMILY=pacman ;;
        *" suse "*|*" opensuse "*) DISTRO_FAMILY=zypper ;;
      esac
      # Use apenas um gerenciador nativo inequivoco em distros desconhecidas.
      if [[ "$DISTRO_FAMILY" == desconhecida && "$release_file" == /etc/os-release ]]; then
        local -a detected=()
        # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
        # seguinte.
        command -v apt-get >/dev/null && command -v dpkg-query >/dev/null && detected+=(apt)
        # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
        # seguinte.
        command -v pacman >/dev/null && detected+=(pacman)
        # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
        # seguinte.
        command -v zypper >/dev/null && detected+=(zypper)
        # Confere se a dependência/componente já existe antes de escolher a próxima ação.
        if ! command -v zypper >/dev/null && command -v dnf >/dev/null; then detected+=(dnf); fi
        # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
        if (( ${#detected[@]} == 1 )); then DISTRO_FAMILY="${detected[0]}"; fi
      fi
      [[ "$DISTRO_FAMILY" == desconhecida ]] || DISTRO_BACKEND="$DISTRO_FAMILY"
      ;;
  esac
  [[ -n "$DISTRO_BACKEND" ]]
}

# A interface ativa, e nao o ID da distro, decide os ajustes visuais.
# Normaliza XDG_CURRENT_DESKTOP para o identificador interno de desktop, independentemente da
# distro.
detect_desktop() {
  local desktop="${XDG_CURRENT_DESKTOP:-}"
  # Seleciona a implementação aplicável ao valor de "${desktop,,}"; os demais casos seguem os seus
  # próprios caminhos.
  case "${desktop,,}" in
    *cinnamon*) printf '%s\n' cinnamon ;;
    *kde*|*plasma*) printf '%s\n' kde ;;
    *gnome*) printf '%s\n' gnome ;;
    *xfce*) printf '%s\n' xfce ;;
    *mate*) printf '%s\n' mate ;;
    *) if [[ -n "$desktop" ]]; then printf '%s\n' generic; else printf '%s\n' other; fi ;;
  esac
}
