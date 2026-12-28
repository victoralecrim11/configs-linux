#!/usr/bin/env bash
# Primitivas compartilhadas de mensagens, sessão gráfica, confirmação, logs, backups e transações
# APT seguras.
# Funcoes comuns. YES e DRY_RUN sao definidas pelo instalador.
# Escreve informação de andamento no stdout.
info() { printf '[INFO] %s\n' "$*"; }
# Escreve aviso no stderr sem interromper o chamador.
warn() { printf '[AVISO] %s\n' "$*" >&2; }
# Relata erro no stderr e encerra com código diferente de zero.
die() { printf '[ERRO] %s\n' "$*" >&2; exit 1; }
# Interrompe se a dependência executável não está no PATH.
require_cmd() { command -v "$1" >/dev/null 2>&1 || die "Comando obrigatorio nao encontrado: $1"; }

# Verifica a sessao grafica deste processo, nao se ha um desktop aberto em paralelo.
# "su - usuario" pode perder o contexto grafico do SDDM.
# Confirma que WAYLAND_DISPLAY identifica um socket real da sessão, inclusive quando o caminho é
# absoluto.
wayland_socket_ok() {
  local display="${WAYLAND_DISPLAY:-}" runtime="${XDG_RUNTIME_DIR:-}" socket
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -n "$display" ]] || return 1
  if [[ "$display" == /* ]]; then
    socket="$display"
  else
    # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
    [[ -n "$runtime" ]] || return 1
    socket="$runtime/$display"
  fi
  [[ -S "$socket" ]]
}
# Exige Plasma/KDE, Wayland e socket acessível neste processo.
kde_wayland_session_ok() {
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "${XDG_SESSION_TYPE:-}" == wayland ]] || return 1
  # Seleciona a implementação aplicável ao valor de "${XDG_CURRENT_DESKTOP:-}"; os demais casos
  # seguem os seus próprios caminhos.
  case "${XDG_CURRENT_DESKTOP:-}" in
    *KDE*|*Plasma*) ;;
    *) return 1 ;;
  esac
  wayland_socket_ok
}
# Exige Cinnamon X11, DISPLAY e barramento D-Bus da sessão do usuário.
cinnamon_session_ok() {
  [[ "${XDG_CURRENT_DESKTOP:-}" == *[Cc]innamon* && "${XDG_SESSION_TYPE:-}" == x11 &&
     -n "${DISPLAY:-}" && -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]
}
# Mostra contexto gráfico e loginctl para diagnosticar ambiente perdido por sudo/su.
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
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v loginctl >/dev/null 2>&1; then
    loginctl_details="$(loginctl show-session self -p Type -p Desktop 2>/dev/null | tr '\n' ' ' || true)"
    [[ -z "$loginctl_details" ]] ||
      info "Sessao logind deste processo: $loginctl_details"
  fi
}
# Falha antes de modificar o desktop quando a sessão Wayland não puder ser acessada.
require_kde_wayland_session() {
  kde_wayland_session_ok && return 0
  print_graphical_diagnostics
  die "Terminal sem acesso valido a sessao KDE Plasma Wayland. Feche Konsole, abra-o novamente pelo menu do KDE apos entrar no SDDM e execute como usuario normal. Nao use 'su -', 'sudo su' nem 'sudo bash install.sh'. Use 'bash install.sh --check-session' para diagnosticar sem instalar."
}
# Escolhe confirmação automática, --yes ou pergunta em terminal, sem aceitar execução ambígua não
# interativa.
confirm() {
  local resposta=""
  if (( ${PROFILE_AUTOMATIC:-0} )); then info "Confirmado pelo perfil selecionado: $1"; return 0; fi
  if (( ${YES:-0} )); then info "Confirmado por --yes: $1"; return 0; fi
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -t 0 ]] || die "Execucao sem terminal: use --dry-run ou confirme explicitamente com --yes."
  # Lê o valor/registro sem interpretar escapes de barra invertida.
  read -r -p "$1 [s/N] " resposta || return 1
  [[ "$resposta" =~ ^[sSyY]$ ]]
}
# Cria área privada de estado e duplica stdout/stderr em log local.
prepare_state() {
  # Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
  STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2"
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p -- "$STATE_DIR/backups" || die "Nao foi possivel criar $STATE_DIR"
  LOG_FILE="$STATE_DIR/install-$(date +%Y%m%d-%H%M%S)-$$.log"
  # Substitui o processo atual pela ferramenta delegada; repassa seus argumentos e código de saída.
  exec > >(tee -a "$LOG_FILE") 2>&1
  info "Log: $LOG_FILE"
}
# Copia arquivos de configuração Plasma/KWin/Krema existentes para uma pasta de recuperação por
# execução.
backup_kde() {
  local backup="$STATE_DIR/backups/$(date +%Y%m%d-%H%M%S)-$$" f
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p -- "$backup"
  # Percorre os itens disponíveis, usando f como o elemento corrente de cada iteração.
  for f in kdeglobals kwinrc plasmashellrc plasma-org.kde.plasma.desktop-appletsrc ksmserverrc kremarc; do
    [[ ! -f "${XDG_CONFIG_HOME:-$HOME/.config}/$f" ]] || cp -p -- "${XDG_CONFIG_HOME:-$HOME/.config}/$f" "$backup/$f"
  done
  info "Backup local KDE: $backup"
}
# APT -y nao evita dialogos debconf/dpkg. Limitar o frontend nao interativo
# a transacoes do perfil automatico, preservando conffiles locais e sem
# reiniciar servicos por escolha automatica do needrestart. Nunca alterar
# configuracoes globais do APT nem passar respostas genericas a terceiros.
# Limita opções de debconf/dpkg/needrestart à transação automática, sem mudar a configuração global.
profile_apt_install() {
  if (( ${PROFILE_AUTOMATIC:-0} )); then
    sudo env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l apt-get -o Dpkg::Options::=--force-confold "$@"
  else
    # Delega a operação ao gerenciador nativo; preserve as opções de validação e a política de não
    # remoção.
    sudo apt-get "$@"
  fi
}
# Executa dpkg respeitando conffiles locais na instalação automática.
profile_dpkg_install() {
  if (( ${PROFILE_AUTOMATIC:-0} )); then
    sudo env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l dpkg --force-confold "$@"
  else
    # Delega a operação ao gerenciador nativo; preserve as opções de validação e a política de não
    # remoção.
    sudo dpkg "$@"
  fi
}
APT_UPDATED=0
# Atualiza índices APT uma vez conforme o estado da execução.
apt_update() {
  if (( !APT_UPDATED )); then
    # Delega a operação ao gerenciador nativo; preserve as opções de validação e a política de não
    # remoção.
    sudo apt-get update || die "Falha ao atualizar o indice do APT."
    APT_UPDATED=1
  fi
}
# Simula resolução de dependências e recusa transações com remoções antes de instalar.
apt_install_safe() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local label="$1" raw pkg simulation
  shift
  local to_install=()
  apt_update
  local -A seen=()
  # Percorre os itens disponíveis, usando raw como o elemento corrente de cada iteração.
  for raw in "$@"; do
    if ! pkg="$(package_pick "$raw")"; then
      warn "Pacote indisponivel no APT de $DISTRO_NAME: $raw"
      continue
    fi
    [[ -z "${seen[$pkg]+x}" ]] || continue
    seen[$pkg]=1
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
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
# Consulta presença de um componente pelo backend de pacotes selecionado.
has_package() {
  local pkg
  # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
  while IFS= read -r pkg; do
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
    if package_native_installed "$pkg"; then return 0; fi
  done < <(package_candidates "$1")
  return 1
}
