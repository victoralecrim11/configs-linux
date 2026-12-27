#!/usr/bin/env bash
# Backend CachyOS (Pacman). Somente repositorios configurados pelo sistema.
# AUR nao entra aqui: requer consentimento explicito e helper separado.
ARCH_SYNC_DONE=0

# Catalogo de nomes equivalentes. A primeira opcao e a preferida.
# Nao adicione repositorios externos para resolver nomes de pacotes.
package_family() {
  case "${DISTRO_BACKEND:-}" in
    cachyos|pacman) printf '%s\n' pacman ;;
    fedora|dnf) printf '%s\n' dnf ;;
    zypper) printf '%s\n' zypper ;;
    *) printf '%s\n' apt ;;
  esac
}
package_candidates() {
  local name="$1" family
  family="$(package_family)"
  case "$family:$name" in
    pacman:build-essential) name=base-devel ;;
    pacman:python3|pacman:python3-venv) name=python ;;
    pacman:python3-pip) name=python-pip ;;
    pacman:pipx) name=python-pipx ;;
    pacman:openjdk-21-jdk) name=jdk21-openjdk ;;
    pacman:php-cli|pacman:php-mbstring|pacman:php-xml|pacman:php-curl) name=php ;;
    pacman:fonts-firacode) name=ttf-fira-code ;;
    pacman:fonts-jetbrains-mono) name=ttf-jetbrains-mono ;;
    pacman:fonts-inter) name=inter-font ;;
    pacman:plasma-discover|pacman:plasma-discover-backend-flatpak) name=discover ;;
    pacman:kde-config-flatpak) name=flatpak-kcm ;;
    pacman:librsvg2-bin) name=librsvg ;;
    pacman:docker.io) name=docker ;;
    pacman:docker-compose-v2|pacman:docker-compose-plugin) name=docker-compose ;;
    pacman:docker-buildx-plugin) name=docker-buildx ;;
    apt:docker-compose-v2) printf "%s\n" docker-compose-v2 docker-compose-plugin docker-compose; return ;;
    apt:docker-buildx-plugin) printf "%s\n" docker-buildx-plugin docker-buildx; return ;;
    dnf:docker-buildx-plugin|zypper:docker-buildx-plugin) printf "%s\n" docker-buildx-plugin docker-buildx; return ;;
    pacman:aspnetcore-runtime-10.0) name=aspnet-runtime-10.0 ;;
    pacman:google-chrome-stable) printf '%s\n' google-chrome; return ;;
    pacman:microsoft-edge-stable) printf '%s\n' microsoft-edge-stable-bin; return ;;
    pacman:code) printf '%s\n' visual-studio-code-bin code; return ;;
    pacman:libfuse2t64) name=fuse2 ;;
    pacman:dconf-cli) name=dconf ;;
    pacman:lm-sensors) name=lm_sensors ;;
    zypper:lm-sensors) printf "%s\n" sensors lm_sensors; return ;;
    *:plank) printf '%s\n' plank-reloaded plank; return ;;
    apt:libfuse2t64) printf '%s\n' libfuse2t64 libfuse2; return ;;
    dnf:python3-venv|zypper:python3-venv) name=python3 ;;
    dnf:pipx) printf '%s\n' pipx python3-pipx; return ;;
    zypper:pipx) printf '%s\n' python3-pipx pipx; return ;;
    dnf:openjdk-21-jdk|zypper:openjdk-21-jdk) name=java-21-openjdk-devel ;;
    dnf:fonts-firacode) name=fira-code-fonts ;;
    dnf:fonts-jetbrains-mono) name=jetbrains-mono-fonts ;;
    dnf:fonts-inter) name=rsms-inter-fonts ;;
    zypper:fonts-firacode) printf '%s\n' fira-code-fonts font-fira-code; return ;;
    zypper:fonts-jetbrains-mono) printf '%s\n' jetbrains-mono-fonts font-jetbrains-mono; return ;;
    zypper:fonts-inter) printf '%s\n' inter-fonts rsms-inter-fonts; return ;;
    dnf:plasma-discover|dnf:plasma-discover-backend-flatpak) name=plasma-discover ;;
    zypper:plasma-discover|zypper:plasma-discover-backend-flatpak) printf '%s\n' discover6 discover; return ;;
    dnf:kde-config-flatpak|zypper:kde-config-flatpak) printf '%s\n' flatpak-kcm kcm_flatpak; return ;;
    dnf:librsvg2-bin|zypper:librsvg2-bin) name=librsvg2-tools ;;
    dnf:docker.io) printf '%s\n' moby-engine docker-ce; return ;;
    zypper:docker.io) name=docker ;;
    dnf:docker-compose-v2|zypper:docker-compose-v2) printf '%s\n' docker-compose-plugin docker-compose; return ;;
    dnf:libfuse2t64) name=fuse-libs ;;
    zypper:libfuse2t64) name=libfuse2 ;;
    dnf:dconf-cli|zypper:dconf-cli) name=dconf ;;
    dnf:papirus-icon-theme) name=papirus-icon-theme ;;
    zypper:papirus-icon-theme) printf '%s\n' papirus-icon-theme papirus-icon-theme-dark; return ;;
    dnf:ca-certificates|zypper:ca-certificates) name=ca-certificates ;;
  esac
  printf '%s\n' "$name"
}
package_resolve() {
  local -a options
  mapfile -t options < <(package_candidates "$1")
  printf '%s\n' "${options[0]}"
}
package_native_installed() {
  local pkg="$1"
  case "$(package_family)" in
    apt) dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q '^install ok installed$' ;;
    pacman) pacman -Q "$pkg" >/dev/null 2>&1 ;;
    dnf|zypper) rpm -q "$pkg" >/dev/null 2>&1 ;;
  esac
}
package_native_available() {
  local pkg="$1" candidate
  case "$(package_family)" in
    apt)
      candidate="$(LC_ALL=C apt-cache policy "$pkg" 2>/dev/null | awk '/Candidate:/{print $2;exit}')" || return 1
      [[ -n "$candidate" && "$candidate" != "(none)" ]] ;;
    pacman) pacman -Si "$pkg" >/dev/null 2>&1 ;;
    dnf)
      # DNF4/5: repoquery quando disponivel; list como fallback.
      if candidate="$(LC_ALL=C dnf -q repoquery --available --qf '%{name}' "$pkg" 2>/dev/null)" &&
         grep -Fxq "$pkg" <<< "$candidate"; then return 0; fi
      candidate="$(LC_ALL=C dnf -q list --available "$pkg" 2>/dev/null)" || return 1
      awk -v pkg="$pkg" 'index($1,pkg ".")==1 {found=1} END{exit !found}' <<< "$candidate" ;;
    zypper)
      LC_ALL=C zypper --non-interactive --xmlout search --match-exact --type package "$pkg" 2>/dev/null |
        grep -Fq "name=\"$pkg\"" ;;
  esac
}
package_pick() {
  local pkg; local -a options
  mapfile -t options < <(package_candidates "$1")
  for pkg in "${options[@]}"; do
    if package_native_installed "$pkg"; then printf '%s\n' "$pkg"; return 0; fi
  done
  for pkg in "${options[@]}"; do
    if package_native_available "$pkg"; then printf '%s\n' "$pkg"; return 0; fi
  done
  return 1
}
pacman_install_safe() {
  local label="$1" raw pkg
  shift
  local -a wanted=() absent=()
  local -A seen=()
  for raw in "$@"; do
    if ! pkg="$(package_pick "$raw")"; then
      absent+=("$raw")
      continue
    fi
    [[ -z "${seen[$pkg]+x}" ]] || continue
    seen[$pkg]=1
    if pacman -Q "$pkg" >/dev/null 2>&1; then
      info "Ja instalado: $pkg"
      continue
    fi
    wanted+=("$pkg")
  done
  # Falha antes de qualquer modificacao se o catalogo atual nao reconhecer
  # alguma dependencia obrigatoria. Nao tentar instalar AUR via Pacman.
  for pkg in "${wanted[@]}"; do
    if ! pacman -Si "$pkg" >/dev/null 2>&1; then
      absent+=("$pkg")
    fi
  done
  if (("${#absent[@]}")); then
    die "Pacotes sem candidato nos repositorios Pacman: ${absent[*]}. Atualize mirrors/sistema e revise o catalogo."
  fi
  (("${#wanted[@]}")) || return 0
  info "$label: pacotes ${wanted[*]}"
  if (( !ARCH_SYNC_DONE )); then
    info "Primeira transacao: upgrade COMPLETO (pacman -Syu); revise conflitos antes de confirmar."
    sudo pacman -Syu --needed "${wanted[@]}" ||
      die "Transacao Pacman abortada ou falhou ($label)."
    ARCH_SYNC_DONE=1
  else
    sudo pacman -S --needed "${wanted[@]}" ||
      die "Falha ao instalar pacotes Pacman ($label)."
  fi
}

# DNF/Zypper: consulte os repositorios existentes e nao habilite repos externos.
# A simulacao bloqueia remocoes antes da transacao; nenhuma opcao allowerasing.
profile_rpm_install() {
  local backend="$1"; shift
  if (( ${PROFILE_AUTOMATIC:-0} )); then
    case "$backend" in
      dnf) sudo dnf -y "$@" ;;
      zypper) sudo zypper --non-interactive "$@" ;;
      *) return 1 ;;
    esac
  else
    sudo "$backend" "$@"
  fi
}
rpm_install_safe() {
  local label="$1" raw pkg family simulation rc=0
  shift
  local -a wanted=()
  local -A seen=()
  family="$(package_family)"
  for raw in "$@"; do
    if ! pkg="$(package_pick "$raw")"; then warn "Pacote indisponivel ($family): $raw"; continue; fi
    [[ -z "${seen[$pkg]+x}" ]] || continue
    seen[$pkg]=1
    if package_native_installed "$pkg"; then info "Ja instalado: $pkg"; else wanted+=("$pkg"); fi
  done
  (( ${#wanted[@]} )) || return 0
  if [[ "$family" == dnf ]]; then
    simulation="$(LC_ALL=C sudo dnf --assumeno install "${wanted[@]}" 2>&1)" || rc=$?
    # DNF retorna 1 quando --assumeno cancela uma transacao valida.
    if (( rc != 0 )) && ! grep -Eq 'Transaction Summary|Transaction summary' <<< "$simulation"; then
      die "Simulacao DNF falhou ($label): $simulation"
    fi
  else
    simulation="$(LC_ALL=C sudo zypper --non-interactive install --dry-run --no-recommends "${wanted[@]}" 2>&1)" ||
      die "Simulacao Zypper falhou ($label): $simulation"
  fi
  if grep -Eiq '^[[:space:]]*(Removing|Remove|Erasing|Removed|Obsoleting|Replacing)([[:space:]:]|$)|packages? (is|are|will be) (going to be )?removed|packages? to remove|[1-9][0-9]*[[:space:]]+packages? (to be )?removed' <<< "$simulation"; then
    die "Transacao $family removeria/substituiria pacotes ($label): $simulation"
  fi
  info "$label: instalando ${wanted[*]}"
  case "$family" in
    dnf) profile_rpm_install dnf install "${wanted[@]}" || die "Falha DNF ($label)" ;;
    zypper) profile_rpm_install zypper install --no-recommends "${wanted[@]}" || die "Falha Zypper ($label)" ;;
  esac
}
package_install_safe() {
  case "$(package_family)" in
    apt) apt_install_safe "$@" ;;
    pacman) pacman_install_safe "$@" ;;
    dnf|zypper) rpm_install_safe "$@" ;;
  esac
}
# Recursos opcionais nao impedem os itens disponiveis, inclusive no Pacman.
package_install_optional() {
  local label="$1" raw pkg; shift
  local -a available=()
  if [[ "$(package_family)" == apt ]]; then apt_update; fi
  for raw in "$@"; do
    if pkg="$(package_pick "$raw")"; then available+=("$raw")
    else warn "$label: indisponivel: $raw"; fi
  done
  (( ${#available[@]} == 0 )) || package_install_safe "$label" "${available[@]}"
}

aur_install_confirmed() {
  local pkg="$1" helper=""
  if command -v paru >/dev/null 2>&1; then
    helper=paru
  elif command -v yay >/dev/null 2>&1; then
    helper=yay
  else
    [[ "${DISTRO_BACKEND:-}" == cachyos ]] || { warn "Instale paru/yay manualmente para usar AUR."; return 1; }
    confirm "O CachyOS nao possui paru/yay instalado. Instalar paru pelo repositorio oficial antes de acessar o AUR?" ||
      die "Sem helper AUR; etapa '$pkg' cancelada."
    package_install_safe "Helper AUR (repositorio CachyOS)" paru
    command -v paru >/dev/null 2>&1 ||
      die "Paru nao encontrado apos instalacao pelo Pacman."
    helper=paru
  fi
  confirm "Instalar '$pkg' pelo AUR com $helper? Confira o PKGBUILD e as perguntas do helper." ||
    die "Instalacao AUR nao autorizada."
  package_install_safe "Dependencias para compilar pacotes AUR" base-devel git
  "$helper" -S --needed "$pkg" ||
    die "Falha ou cancelamento da instalacao AUR ($pkg)."
}
