#!/usr/bin/env bash
# /etc/os-release e dados, nunca execute seu conteudo. Fixtures nao consultam o host.
detect_platform() {
  local release_file="${1:-/etc/os-release}"
  DISTRO_ID="" DISTRO_VERSION="" DISTRO_NAME="" DISTRO_CODENAME="" DISTRO_UBUNTU_CODENAME="" DISTRO_FAMILY=desconhecida DISTRO_BACKEND=""
  local ID="" ID_LIKE="" VERSION_ID="" PRETTY_NAME="" chave valor
  [[ -r "$release_file" ]] || return 1
  while IFS='=' read -r chave valor || [[ -n "$chave" ]]; do
    valor="${valor#\"}"; valor="${valor%\"}"
    valor="${valor#\'}"; valor="${valor%\'}"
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
      case " ${ID_LIKE,,} " in
        *" debian "*|*" ubuntu "*) DISTRO_FAMILY=apt ;;
        *" fedora "*|*" rhel "*|*" centos "*) DISTRO_FAMILY=dnf ;;
        *" arch "*) DISTRO_FAMILY=pacman ;;
        *" suse "*|*" opensuse "*) DISTRO_FAMILY=zypper ;;
      esac
      # Use apenas um gerenciador nativo inequivoco em distros desconhecidas.
      if [[ "$DISTRO_FAMILY" == desconhecida && "$release_file" == /etc/os-release ]]; then
        local -a detected=()
        command -v apt-get >/dev/null && command -v dpkg-query >/dev/null && detected+=(apt)
        command -v pacman >/dev/null && detected+=(pacman)
        command -v zypper >/dev/null && detected+=(zypper)
        if ! command -v zypper >/dev/null && command -v dnf >/dev/null; then detected+=(dnf); fi
        if (( ${#detected[@]} == 1 )); then DISTRO_FAMILY="${detected[0]}"; fi
      fi
      [[ "$DISTRO_FAMILY" == desconhecida ]] || DISTRO_BACKEND="$DISTRO_FAMILY"
      ;;
  esac
  [[ -n "$DISTRO_BACKEND" ]]
}

# A interface ativa, e nao o ID da distro, decide os ajustes visuais.
detect_desktop() {
  local desktop="${XDG_CURRENT_DESKTOP:-}"
  case "${desktop,,}" in
    *cinnamon*) printf '%s\n' cinnamon ;;
    *kde*|*plasma*) printf '%s\n' kde ;;
    *gnome*) printf '%s\n' gnome ;;
    *xfce*) printf '%s\n' xfce ;;
    *mate*) printf '%s\n' mate ;;
    *) if [[ -n "$desktop" ]]; then printf '%s\n' generic; else printf '%s\n' other; fi ;;
  esac
}
