#!/usr/bin/env bash
# Funcoes comuns. YES e DRY_RUN sao definidas pelo instalador.
info() { printf '[INFO] %s\n' "$*"; }
warn() { printf '[AVISO] %s\n' "$*" >&2; }
die() { printf '[ERRO] %s\n' "$*" >&2; exit 1; }
require_cmd() { command -v "$1" >/dev/null 2>&1 || die "Comando obrigatorio nao encontrado: $1"; }

# Verifica a sessao grafica deste processo, nao se ha um desktop aberto em paralelo.
# "su - usuario" pode perder o contexto grafico do SDDM.
wayland_socket_ok() {
  local display="${WAYLAND_DISPLAY:-}" runtime="${XDG_RUNTIME_DIR:-}" socket
  [[ -n "$display" ]] || return 1
  if [[ "$display" == /* ]]; then
    socket="$display"
  else
    [[ -n "$runtime" ]] || return 1
    socket="$runtime/$display"
  fi
  [[ -S "$socket" ]]
}
kde_wayland_session_ok() {
  [[ "${XDG_SESSION_TYPE:-}" == wayland ]] || return 1
  case "${XDG_CURRENT_DESKTOP:-}" in
    *KDE*|*Plasma*) ;;
    *) return 1 ;;
  esac
  wayland_socket_ok
}
cinnamon_session_ok() {
  [[ "${XDG_CURRENT_DESKTOP:-}" == *[Cc]innamon* && "${XDG_SESSION_TYPE:-}" == x11 &&
     -n "${DISPLAY:-}" && -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]
}
print_graphical_diagnostics() {
  local group_list="" loginctl_details=""
  group_list="$(id -nG 2>/dev/null || true)"
  info "Usuario efetivo: $(id -un) (UID=$(id -u))"
  info "Grupos da sessao: $group_list"
  info "XDG_SESSION_TYPE=${XDG_SESSION_TYPE:-<ausente>}"
  info "XDG_CURRENT_DESKTOP=${XDG_CURRENT_DESKTOP:-<ausente>}"
  info "WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-<ausente>}"
  info "XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-<ausente>}"
  if wayland_socket_ok; then
    info "Socket Wayland: acessivel neste shell"
  else
    warn "Socket Wayland: ausente ou inacessivel neste shell"
  fi
  if command -v loginctl >/dev/null 2>&1; then
    loginctl_details="$(loginctl show-session self -p Type -p Desktop 2>/dev/null | tr '\n' ' ' || true)"
    [[ -z "$loginctl_details" ]] ||
      info "Sessao logind deste processo: $loginctl_details"
  fi
}
require_kde_wayland_session() {
  kde_wayland_session_ok && return 0
  print_graphical_diagnostics
  die "Terminal sem acesso valido a sessao KDE Plasma Wayland. Feche Konsole, abra-o novamente pelo menu do KDE apos entrar no SDDM e execute como usuario normal. Nao use 'su -', 'sudo su' nem 'sudo bash install.sh'. Use 'bash install.sh --check-session' para diagnosticar sem instalar."
}
confirm() {
  local resposta=""
  if (( ${PROFILE_AUTOMATIC:-0} )); then info "Confirmado pelo perfil selecionado: $1"; return 0; fi
  if (( ${YES:-0} )); then info "Confirmado por --yes: $1"; return 0; fi
  [[ -t 0 ]] || die "Execucao sem terminal: use --dry-run ou confirme explicitamente com --yes."
  read -r -p "$1 [s/N] " resposta || return 1
  [[ "$resposta" =~ ^[sSyY]$ ]]
}
prepare_state() {
  STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2"
  mkdir -p -- "$STATE_DIR/backups" || die "Nao foi possivel criar $STATE_DIR"
  LOG_FILE="$STATE_DIR/install-$(date +%Y%m%d-%H%M%S)-$$.log"
  exec > >(tee -a "$LOG_FILE") 2>&1
  info "Log: $LOG_FILE"
}
backup_kde() {
  local backup="$STATE_DIR/backups/$(date +%Y%m%d-%H%M%S)-$$" f
  mkdir -p -- "$backup"
  for f in kdeglobals kwinrc plasmashellrc plasma-org.kde.plasma.desktop-appletsrc ksmserverrc kremarc; do
    [[ ! -f "${XDG_CONFIG_HOME:-$HOME/.config}/$f" ]] || cp -p -- "${XDG_CONFIG_HOME:-$HOME/.config}/$f" "$backup/$f"
  done
  info "Backup local KDE: $backup"
}
# APT -y nao evita dialogos debconf/dpkg. Limitar o frontend nao interativo
# a transacoes do perfil automatico, preservando conffiles locais e sem
# reiniciar servicos por escolha automatica do needrestart. Nunca alterar
# configuracoes globais do APT nem passar respostas genericas a terceiros.
profile_apt_install() {
  if (( ${PROFILE_AUTOMATIC:-0} )); then
    sudo env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l apt-get -o Dpkg::Options::=--force-confold "$@"
  else
    sudo apt-get "$@"
  fi
}
profile_dpkg_install() {
  if (( ${PROFILE_AUTOMATIC:-0} )); then
    sudo env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l dpkg --force-confold "$@"
  else
    sudo dpkg "$@"
  fi
}
APT_UPDATED=0
apt_update() {
  if (( !APT_UPDATED )); then
    sudo apt-get update || die "Falha ao atualizar o indice do APT."
    APT_UPDATED=1
  fi
}
apt_install_safe() {
  local label="$1" raw pkg simulation
  shift
  local to_install=()
  apt_update
  local -A seen=()
  for raw in "$@"; do
    if ! pkg="$(package_pick "$raw")"; then
      warn "Pacote indisponivel no APT de $DISTRO_NAME: $raw"
      continue
    fi
    [[ -z "${seen[$pkg]+x}" ]] || continue
    seen[$pkg]=1
    if package_native_installed "$pkg"; then info "Ja instalado: $pkg"; else to_install+=("$pkg"); fi
  done
  (("${#to_install[@]}")) || return 0
  simulation="$(LC_ALL=C apt-get --simulate install "${to_install[@]}" 2>&1)" ||
    die "Simulacao APT falhou ($label): $simulation"
  if grep -Eq '^(Remv|Purg) ' <<< "$simulation"; then
    printf '%s\n' "$simulation" >&2
    die "APT removeria pacotes existentes. Cancelando $label."
  fi
  info "$label: instalando ${to_install[*]}"
  profile_apt_install install --no-remove -y "${to_install[@]}" || die "Falha na instalacao de $label"
}
has_package() {
  local pkg
  while IFS= read -r pkg; do
    if package_native_installed "$pkg"; then return 0; fi
  done < <(package_candidates "$1")
  return 1
}
