#!/usr/bin/env bash
# Linux Hybrid Installer 4.0: instalacao adaptativa APT/Pacman/DNF/Zypper.
set -Eeuo pipefail

PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/platform.sh
source "$PROJECT_ROOT/lib/platform.sh"
# shellcheck source=lib/core.sh
source "$PROJECT_ROOT/lib/core.sh"
# shellcheck source=lib/pacman.sh
source "$PROJECT_ROOT/lib/pacman.sh"
# shellcheck source=lib/php-dev.sh
source "$PROJECT_ROOT/lib/php-dev.sh"
# shellcheck source=lib/install-status.sh
source "$PROJECT_ROOT/lib/install-status.sh"
# shellcheck source=lib/krema.sh
source "$PROJECT_ROOT/lib/krema.sh"
# shellcheck source=lib/premium.sh
source "$PROJECT_ROOT/lib/premium.sh"
# shellcheck source=lib/full-visual.sh
source "$PROJECT_ROOT/lib/full-visual.sh"
# shellcheck source=lib/docker.sh
source "$PROJECT_ROOT/lib/docker.sh"
# shellcheck source=lib/virtualbox.sh
source "$PROJECT_ROOT/lib/virtualbox.sh"
# shellcheck source=lib/dev.sh
source "$PROJECT_ROOT/lib/dev.sh"
# shellcheck source=lib/browsers.sh
source "$PROJECT_ROOT/lib/browsers.sh"
# shellcheck source=lib/dev-ai-tools.sh
source "$PROJECT_ROOT/lib/dev-ai-tools.sh"
# shellcheck source=lib/google-dev.sh
source "$PROJECT_ROOT/lib/google-dev.sh"
# shellcheck source=lib/lm-studio.sh
source "$PROJECT_ROOT/lib/lm-studio.sh"
# shellcheck source=lib/flatpak-discover.sh
source "$PROJECT_ROOT/lib/flatpak-discover.sh"
# shellcheck source=lib/common-desktop.sh
source "$PROJECT_ROOT/lib/common-desktop.sh"
source "$PROJECT_ROOT/lib/kde-dark.sh"
source "$PROJECT_ROOT/lib/system-tools.sh"
source "$PROJECT_ROOT/lib/xfce-magic-lamp.sh"

DRY_RUN=0
YES=0
INTERACTIVE=0
PROFILE_AUTOMATIC=0
PROFILE=""
WITH_NODE=0
WITH_DOCKER=0
WITH_DOCKER_DESKTOP=0
DOCKER_ONLY=0
VIRTUALBOX_ONLY=0
TOOLS_ONLY=0
RAM_MODE=""
LEAN_STARTUP_ONLY=0
FIX_WINDOW_BUTTONS=0
XFCE_MAGIC_LAMP=""
XFCE_TASKBAR=""
WITH_DOTNET=0
WITH_VSCODE=0
WITH_CHROME=0
WITH_EDGE=0
BROWSERS_ONLY=0
WITH_VISUAL_PRESETS=0
DETECT_ONLY=0
CHECK_SESSION=0
LIST_PROFILES=0
VERIFY_PROFILE=""
OS_RELEASE_FILE="/etc/os-release"

help_text() {
  cat <<'HELP'
Linux Hybrid Setup 4.0
Uso: bash install.sh [--profile premium|dev-fullstack|full] [opcoes]
  --profile premium   KDE + Krema ou Cinnamon + Plank (alias: visual)
  --profile dev-fullstack  NVM, Node.js LTS, Java, Python, PHP, Distrobox/Podman e ferramentas de desenvolvimento (alias: dev)
  --profile full      Premium + Dev Fullstack
  --dry-run           Mostrar plano SEM modificar arquivos ou usar sudo
  --detect            Detectar a distro sem instalar
  --check-session     Diagnosticar acesso a KDE Wayland e sudo sem instalar
  --status            Listar perfis de instalacao registrados e pacotes atuais
  --list-profiles     Alias de --status (nao lista perfis visuais KDE)
  --verify-profile N  Conferir pacotes de premium, dev-fullstack ou full
  --yes               Confirmar etapas (ja e o padrao na instalacao por perfil)
  --interactive       Voltar a perguntar antes de cada etapa do perfil
  --with-node         Opcional: incluir tambem Node.js e npm da distro
  --with-docker       Alias legado: Docker Engine + Compose + Buildx ja incluidos em Dev/Full
  --with-docker-desktop  Incluir Docker Desktop (opcional, exige KVM/x86_64)
  --docker-only       Instalar somente Docker; combine com --with-docker-desktop
  --virtualbox-only   Instalar somente VirtualBox; ja incluido em Dev/Full
  --tools-only        Instalar somente ferramentas de busca/hardware/diagnostico
  --xfce-taskbar icons|labels|status  Configurar rotulos da barra de tarefas XFCE
  --xfce-magic-lamp on|off|status  Magic Lamp opcional no Mint XFCE X11 (Compiz)
  --fix-window-buttons  Corrigir botoes de janela Cinnamon/GTK sem reinstalar
  --lean-startup      Aplicar inicio manual de apps/servicos opcionais (sem reinstalar)
  --diagnose-ram      Relatorio somente leitura de RAM, boot e autostart
  --optimize-ram      Revisar RAM e desabilitar grupo opcional no boot, com confirmacao
  --with-dotnet       Alias legado: .NET 10 ja incluido em todos os perfis
  --with-vscode       Alias legado: VS Code ja incluido em Dev/Full
  --with-chrome       Google Chrome (opcional, Dev/Full)
  --with-edge         Microsoft Edge (opcional, Dev/Full)
  --browsers-only    Instalar somente os navegadores escolhidos, sem aplicar perfil
  --with-visual-presets  Registrar presets KDE; Cinnamon possui catalogo integrado
  --os-release FILE   Apenas com --dry-run: testar a deteccao com fixture
  -h, --help          Ajuda

Backends: APT, Pacman, DNF e Zypper. Versoes novas usam os repositorios nativos.
Perfis visuais completos: Cinnamon X11 e KDE Plasma 6/Wayland; outras sessoes recebem recursos comuns.
Compatibilidade de pacotes e feeds externos e verificada separadamente.
Os extras dev sao opcionais para evitar adicionar repositorios sem necessidade.
Sem --profile, escolha interativa quando executado no terminal.
Selecionar um perfil autoriza suas etapas, inclusive repositorios documentados.
Senha sudo, conflitos Pacman, revisao AUR e dialogos externos de seguranca podem exigir intervencao.
HELP
}

while (($#)); do
  case "$1" in
    --profile) (($#>=2)) || die "Falta perfil."; PROFILE="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    --detect) DETECT_ONLY=1; shift ;;
    --check-session) CHECK_SESSION=1; shift ;;
    --status|--list-profiles) LIST_PROFILES=1; shift ;;
    --verify-profile)
      (($#>=2)) || die "Falta perfil para --verify-profile."
      VERIFY_PROFILE="$2"; shift 2 ;;
    --yes) YES=1; shift ;;
    --interactive) INTERACTIVE=1; shift ;;
    --with-node) WITH_NODE=1; shift ;;
    --with-docker) WITH_DOCKER=1; shift ;;
    --with-docker-desktop) WITH_DOCKER_DESKTOP=1; shift ;;
    --docker-only) DOCKER_ONLY=1; shift ;;
    --virtualbox-only) VIRTUALBOX_ONLY=1; shift ;;
    --tools-only) TOOLS_ONLY=1; shift ;;
    --lean-startup) LEAN_STARTUP_ONLY=1; shift ;;
    --fix-window-buttons) FIX_WINDOW_BUTTONS=1; shift ;;
    --xfce-taskbar)
      (($#>=2)) || die "Falta icons|labels|status."
      [[ -z "$XFCE_TASKBAR" ]] || die "Modo barra XFCE duplicado."
      case "$2" in icons|labels|status) XFCE_TASKBAR="$2" ;; *) die "Use icons|labels|status." ;; esac
      shift 2 ;;
    --xfce-magic-lamp)
      (($#>=2)) || die "Falta on|off|status."
      [[ -z "$XFCE_MAGIC_LAMP" ]] || die "Modo Magic Lamp duplicado."
      case "$2" in on|off|status) XFCE_MAGIC_LAMP="$2" ;; *) die "Use on|off|status." ;; esac
      shift 2 ;;
    --diagnose-ram) [[ -z "$RAM_MODE" ]] || die "Modo RAM duplicado."; RAM_MODE=diagnosticar; shift ;;
    --optimize-ram) [[ -z "$RAM_MODE" ]] || die "Modo RAM duplicado."; RAM_MODE=otimizar; shift ;;
    --with-dotnet) WITH_DOTNET=1; shift ;;
    --with-vscode) WITH_VSCODE=1; shift ;;
    --with-chrome) WITH_CHROME=1; shift ;;
    --with-edge) WITH_EDGE=1; shift ;;
    --browsers-only) BROWSERS_ONLY=1; shift ;;
    --with-visual-presets) WITH_VISUAL_PRESETS=1; shift ;;
    --os-release) (($#>=2)) || die "Falta caminho."; OS_RELEASE_FILE="$2"; shift 2 ;;
    -h|--help) help_text; exit 0 ;;
    *) die "Argumento desconhecido: $1. Execute --help." ;;
  esac
done

if (( INTERACTIVE && YES )); then die "--interactive e --yes sao mutuamente exclusivos."; fi
if (( INTERACTIVE )) && { (( DETECT_ONLY || CHECK_SESSION || LIST_PROFILES || TOOLS_ONLY || DOCKER_ONLY || VIRTUALBOX_ONLY || BROWSERS_ONLY || LEAN_STARTUP_ONLY || FIX_WINDOW_BUTTONS )) || [[ -n "$VERIFY_PROFILE" || -n "$RAM_MODE" ]]; }; then
  die "--interactive e exclusivo da instalacao por perfil."
fi

if [[ "$OS_RELEASE_FILE" != "/etc/os-release" && "$DRY_RUN" -ne 1 ]]; then
  die "--os-release e exclusivo de --dry-run (na instalacao real usamos /etc/os-release)."
fi

apply_lean_startup() {
  if ! command -v python3 >/dev/null; then
    warn "Inicializacao manual: Python 3 indisponivel; execute --lean-startup depois."
    return 1
  fi
  python3 "$PROJECT_ROOT/scripts/lean-startup.py" apply
}
if [[ -n "$XFCE_TASKBAR" ]]; then
  [[ -z "$XFCE_MAGIC_LAMP" && -z "$PROFILE" && -z "$VERIFY_PROFILE" && -z "$RAM_MODE" ]] &&
    (( !YES && !INTERACTIVE && !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES &&
       !TOOLS_ONLY && !DOCKER_ONLY && !VIRTUALBOX_ONLY && !BROWSERS_ONLY && !LEAN_STARTUP_ONLY &&
       !FIX_WINDOW_BUTTONS && !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP &&
       !WITH_DOTNET && !WITH_VSCODE && !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) ||
    die "--xfce-taskbar deve ser usado isoladamente (aceita --dry-run)."
  taskbar_args=("$XFCE_TASKBAR")
  if (( DRY_RUN )); then taskbar_args+=(--dry-run); fi
  exec bash "$PROJECT_ROOT/scripts/xfce-taskbar.sh" "${taskbar_args[@]}"
fi
if [[ -n "$XFCE_MAGIC_LAMP" ]]; then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" && -z "$RAM_MODE" ]] &&
    (( !YES && !INTERACTIVE && !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES &&
       !TOOLS_ONLY && !DOCKER_ONLY && !VIRTUALBOX_ONLY && !BROWSERS_ONLY && !LEAN_STARTUP_ONLY &&
       !FIX_WINDOW_BUTTONS && !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP &&
       !WITH_DOTNET && !WITH_VSCODE && !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) ||
    die "--xfce-magic-lamp deve ser usado isoladamente (aceita --dry-run)."
  detect_platform "$OS_RELEASE_FILE" || die "Plataforma nao reconhecida."
  DESKTOP_KIND="$(detect_desktop)"
  xfce_magic_lamp_run "$XFCE_MAGIC_LAMP"
  exit $?
fi
if (( FIX_WINDOW_BUTTONS )); then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" && -z "$RAM_MODE" ]] &&
    (( !YES && !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !TOOLS_ONLY && !DOCKER_ONLY &&
       !VIRTUALBOX_ONLY && !BROWSERS_ONLY && !LEAN_STARTUP_ONLY && !WITH_NODE && !WITH_DOCKER &&
       !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE && !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) ||
    die "--fix-window-buttons deve ser usado isoladamente (aceita --dry-run)."
  if (( DRY_RUN )); then
    info "SIMULACAO: sincronizar botoes do Cinnamon, GNOME/GTK, tema escuro e corrigir contraste GTK4 no LMDE 7; sem alteracoes."
    exit 0
  fi
  exec bash "$PROJECT_ROOT/scripts/botoes-cinnamon.sh" --apply
fi
if (( LEAN_STARTUP_ONLY )); then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" && -z "$RAM_MODE" ]] &&
    (( !YES && !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !TOOLS_ONLY && !DOCKER_ONLY &&
       !VIRTUALBOX_ONLY && !BROWSERS_ONLY && !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP &&
       !WITH_DOTNET && !WITH_VSCODE && !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) ||
    die "--lean-startup deve ser usado isoladamente (aceita --dry-run)."
  require_cmd python3
  if (( DRY_RUN )); then exec python3 "$PROJECT_ROOT/scripts/lean-startup.py" plan; fi
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  python3 "$PROJECT_ROOT/scripts/lean-startup.py" plan
  confirm "Aplicar inicio manual de aplicativos e servicos opcionais? Containers automaticos podem nao iniciar no boot." ||
    die "Inicializacao manual cancelada."
  apply_lean_startup
  exit $?
fi

# Deteccao por familia; a versao limita apenas fontes externas especificas.
PLATFORM_OK=0
detect_platform "$OS_RELEASE_FILE" && PLATFORM_OK=1 || true
info "Sistema: ${DISTRO_NAME:-desconhecido}"
info "ID/versao: ${DISTRO_ID:-?} / ${DISTRO_VERSION:-?}"
info "Familia: ${DISTRO_FAMILY:-desconhecida}"
info "Backend: ${DISTRO_BACKEND:-indisponivel}"
DESKTOP_KIND="$(detect_desktop)"
info "Desktop: $DESKTOP_KIND"
info "Sessao: ${XDG_SESSION_TYPE:-ausente}"

if (( TOOLS_ONLY )) || [[ -n "$RAM_MODE" ]]; then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" ]] &&
    (( !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !DOCKER_ONLY && !VIRTUALBOX_ONLY && !BROWSERS_ONLY &&
       !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE &&
       !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) || die "Modo de ferramentas/RAM deve ser usado isoladamente."
  if [[ -n "$RAM_MODE" ]]; then
    (( !TOOLS_ONLY && !YES )) || die "Modo RAM nao aceita --tools-only nem --yes."
    if (( DRY_RUN )) && [[ "$RAM_MODE" == otimizar ]]; then
      exec bash "$PROJECT_ROOT/scripts/diagnostico-ram.sh" otimizar --dry-run
    fi
    exec bash "$PROJECT_ROOT/scripts/diagnostico-ram.sh" "$RAM_MODE"
  fi
  (( PLATFORM_OK )) || die "Gerenciador de pacotes nao reconhecido."
  system_tools_plan
  (( !DRY_RUN )) || exit 0
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  require_cmd sudo
  confirm "Instalar somente ferramentas de sistema?" || die "Instalacao cancelada."
  sudo -v || die "Autenticacao administrativa falhou."
  setup_system_tools
  missing_tools=()
  while IFS= read -r pkg; do
    has_package "$pkg" || missing_tools+=("$pkg")
  done < <(system_tools_packages)
  (( ${#missing_tools[@]} == 0 )) || die "Ferramentas ausentes: ${missing_tools[*]}"
  exit 0
fi

if (( VIRTUALBOX_ONLY )); then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" ]] &&
    (( !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !DOCKER_ONLY && !BROWSERS_ONLY &&
       !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE &&
       !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) || die "--virtualbox-only deve ser usado isoladamente."
  (( PLATFORM_OK )) || die "Gerenciador de pacotes nao reconhecido."
  virtualbox_plan
  (( !DRY_RUN )) || exit 0
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  require_cmd sudo
  confirm "Instalar somente VirtualBox?" || die "Instalacao cancelada."
  sudo -v || die "Autenticacao administrativa falhou."
  setup_virtualbox
  apply_lean_startup
  exit $?
fi

if (( DETECT_ONLY )); then exit 0; fi
if (( LIST_PROFILES )); then
  install_status_display
  exit 0
fi
if [[ -n "$VERIFY_PROFILE" ]]; then
  case "$VERIFY_PROFILE" in premium|dev|dev-fullstack|full) ;; *) die "Perfil invalido em --verify-profile." ;; esac
  [[ "$VERIFY_PROFILE" != dev-fullstack ]] || VERIFY_PROFILE=dev
  record_file="$(install_status_root)/$VERIFY_PROFILE.state"
  prior_extras="$(install_status_read "$record_file" extras)"
  install_status_verify "$VERIFY_PROFILE" "${prior_extras:-none}"
  exit $?
fi
if (( CHECK_SESSION )); then
  print_graphical_diagnostics
  case "$DESKTOP_KIND" in
    cinnamon)
      if cinnamon_session_ok; then info "Sessao Cinnamon X11 acessivel."; exit 0; fi
      warn "Premium Cinnamon exige sessao Cinnamon X11 (nao Wayland). Escolha Cinnamon na tela de login e abra o terminal." ;;
    kde)
      if kde_wayland_session_ok; then info "Sessao KDE Plasma Wayland acessivel para o instalador."; exit 0; fi ;;
  esac
  warn "A instalacao Premium nao deve continuar neste shell; Dev Fullstack continua disponivel."
  exit 1
fi
(( PLATFORM_OK )) || die "Gerenciador de pacotes nao reconhecido; este instalador requer APT, Pacman, DNF ou Zypper."

if (( DOCKER_ONLY )); then
  [[ -z "$PROFILE" ]] && (( !BROWSERS_ONLY && !WITH_NODE && !WITH_VSCODE && !WITH_DOTNET && !WITH_VISUAL_PRESETS && !WITH_CHROME && !WITH_EDGE )) || die "--docker-only nao aceita perfil nem outros extras."
  docker_plan
  (( !DRY_RUN )) || exit 0
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  require_cmd sudo
  confirm "Instalar somente Docker e os componentes selecionados?" || die "Instalacao cancelada."
  sudo -v || die "Autenticacao administrativa falhou."
  setup_docker
  apply_lean_startup
  exit $?
fi

if (( BROWSERS_ONLY )); then
  (( WITH_CHROME || WITH_EDGE )) || die "--browsers-only exige --with-chrome e/ou --with-edge."
  [[ -z "$PROFILE" ]] && (( !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_VSCODE && !WITH_DOTNET && !WITH_VISUAL_PRESETS )) || die "--browsers-only nao aceita perfil nem outros extras."
  browser_plan
  (( !DRY_RUN )) || exit 0
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  require_cmd sudo
  confirm "Instalar somente os navegadores selecionados?" || die "Instalacao cancelada."
  sudo -v || die "Autenticacao administrativa falhou."
  setup_requested_browsers
  apply_lean_startup
  exit $?
fi

if [[ -z "$PROFILE" ]]; then
  if (( DRY_RUN )); then
    PROFILE="$([[ "$DISTRO_BACKEND" == lmde ]] && printf dev || printf full)"
  else
    [[ -t 0 ]] || die "Informe --profile premium|dev-fullstack|full em execucao nao interativa."
    printf '\nEscolha o perfil:\n  1) Premium (visual KDE + Krema)\n  2) Dev Fullstack\n  3) Full (ambos)\n'
    read -r -p 'Opcao [1/2/3]: ' escolha
    case "$escolha" in 1) PROFILE=premium ;; 2) PROFILE=dev-fullstack ;; 3) PROFILE=full ;; *) die "Opcao invalida." ;; esac
  fi
fi
[[ "$PROFILE" != "visual" ]] || PROFILE="premium"
# Mantem "dev" como identificador interno para preservar registros dev.state antigos.
[[ "$PROFILE" != "dev-fullstack" ]] || PROFILE="dev"
case "$PROFILE" in premium|dev|full) ;; *) die "Perfil invalido: $PROFILE" ;; esac
CINNAMON_BACKEND=0
if [[ "$DESKTOP_KIND" == cinnamon ]]; then CINNAMON_BACKEND=1; fi
VISUAL_ALLOWED=0
case "$DESKTOP_KIND" in
  cinnamon) if cinnamon_session_ok; then VISUAL_ALLOWED=1; fi ;;
  kde) if kde_wayland_session_ok && command -v kwriteconfig6 >/dev/null && command -v plasmashell >/dev/null &&
    [[ -s "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" ]]; then VISUAL_ALLOWED=1; fi ;;
esac

if [[ "$PROFILE" == premium ]] && (( WITH_NODE || WITH_DOCKER || WITH_DOCKER_DESKTOP || WITH_VSCODE || WITH_CHROME || WITH_EDGE )); then
  die "Extras de desenvolvimento exigem --profile dev-fullstack ou --profile full."
fi
if [[ "$PROFILE" != premium ]]; then WITH_DOCKER=1; fi
if [[ "$PROFILE" == dev ]] && (( WITH_VISUAL_PRESETS )); then
  die "--with-visual-presets exige --profile premium ou --profile full."
fi

# Escolher um perfil (via flag ou menu) autoriza apenas as etapas desse perfil
# e os extras selecionados. Modos isolados ja retornaram acima e ficam inalterados.
if (( ! INTERACTIVE )); then
  YES=1
  PROFILE_AUTOMATIC=1
fi
info "Perfil: $([[ "$PROFILE" == dev ]] && printf dev-fullstack || printf %s "$PROFILE")"
if (( PROFILE_AUTOMATIC )); then
  info "Confirmacoes do perfil: automaticas (use --interactive para revisar cada etapa)."
  info "Inclui repositorios de terceiros documentados e extras selecionados; revise com --dry-run."
else
  info "Confirmacoes do perfil: interativas."
fi
if (( DRY_RUN )); then
  info "SIMULACAO: nenhuma alteracao sera aplicada."
  if [[ "$DESKTOP_KIND" == kde || "$DESKTOP_KIND" == cinnamon ]]; then info "Tema escuro padrao em todos os perfis graficos suportados."; fi
  info "Inicializacao manual: aplicativos opcionais (incluindo Plank), Docker/containerd e servicos dev conhecidos; CopyQ, Touchegg e servicos essenciais preservados."
  if [[ "$PROFILE" != dev ]]; then
    case "$DESKTOP_KIND" in
      cinnamon) info "Premium Cinnamon: Plank, Magic Lamp via Cinnamon Spices, Papirus, painel e dock (requer X11)." ;;
      kde)
        info "Premium: Papirus, Breeze Dark, wallpaper, painel e Krema (requer Plasma 6/Wayland)."
        case "$DISTRO_BACKEND" in
          debian) [[ "$DISTRO_VERSION" =~ ^13(\.|$) ]] && info "Repositorio Krema: OBS Debian_13" || info "Krema: apenas repositorios configurados" ;;
          ubuntu) [[ "$DISTRO_VERSION" =~ ^26\.04(\.|$) ]] && info "Repositorio Krema: PPA isac322/krema" || info "Krema: apenas repositorios configurados" ;;
          cachyos|pacman) info "Krema: AUR (se helper autorizado e PKGBUILD revisado)" ;;
          *) info "Krema: apenas repositorios configurados" ;;
        esac ;;
      xfce) info "Premium visual completo indisponivel em XFCE; aplicar preferencias comuns da barra nativa. Magic Lamp opcional em Mint XFCE X11: --xfce-magic-lamp on." ;;
      *) info "Premium visual indisponivel em $DESKTOP_KIND; instalar apenas os recursos comuns e registrar parcial." ;;
    esac
  fi
  if [[ "$PROFILE" != premium ]]; then
    info "Dev Fullstack: Git, toolchain, Python 3, Java 21, Maven, PHP/Composer, NVM e Node.js LTS."
    info "Ferramentas: Claude Code, Codex CLI, OpenClaude, Desktop Commander (local/remote, sem pareamento); em desktop: Obsidian, Claude Desktop beta, ChatGPT Desktop e LM Studio conforme disponibilidade."
    info "Dev: GitHub CLI, VS Code, OpenCode, Gemini CLI, agy, SDKs Google e (desktop) Antigravity IDE e Eclipse Java."
    info "Extras: node=$WITH_NODE docker=$WITH_DOCKER; vscode=padrao"
    docker_plan
    virtualbox_plan
    info "Distrobox + Podman: pacotes nativos quando disponiveis; sem criar containers ou habilitar servicos."
    browser_plan
    info "Catalogo Developer: $(developer_packages | while IFS= read -r pkg; do package_resolve "$pkg"; done | paste -sd ' ' -)"
  fi
  system_tools_plan
  info "Comum a todos: PHP CLI, Composer, extensoes Laravel, MySQL/PostgreSQL/SQLite, GD, Intl, ZIP."
  info "Comum a todos: .NET SDK 10, .NET Runtime 10 e ASP.NET Core Runtime 10 (quando disponiveis)."
  if [[ "$DISTRO_BACKEND" == debian && "$DISTRO_VERSION" =~ ^13(\.|$) || "$DISTRO_BACKEND" == lmde && "$DISTRO_VERSION" =~ ^7(\.|$) ]]; then
    info "Dotnet: pacote oficial packages-microsoft-prod.deb se necessario, conforme modo de confirmacao."
  fi
  case "$DESKTOP_KIND:$DISTRO_BACKEND" in
    other:*) info "Comum: fontes, Flatpak e Flathub; sem ajustes graficos." ;;
    *:mint|*:lmde) info "Comum: fontes, Flatpak, Mint Software Manager e Flathub." ;;
    *:cachyos) info "Comum: fontes, Flatpak, CachyOS Package Installer e Flathub." ;;
    kde:*) info "Comum: fontes, Flatpak, Discover e Flathub." ;;
    gnome:*) info "Comum: fontes, Flatpak, GNOME Software e Flathub." ;;
    *) info "Comum: fontes, Flatpak e Flathub; preservar desktop atual." ;;
  esac
  if [[ "$DESKTOP_KIND" != other ]]; then
    info "Comum a todos em desktop: Whatsie (com.ktechpit.whatsie, Flathub); sem autostart/login."
  fi
  if [[ "$DESKTOP_KIND" == xfce ]]; then
    info "Comum XFCE: barra nativa com somente icones (sem rotulos); preservar layout e agrupamento."
  fi
  if [[ "$DESKTOP_KIND" == cinnamon ]]; then
    info "Comum Cinnamon X11: botoes minimizar, maximizar e fechar no lado direito; sincronizar GTK, tema escuro padrao e contraste GTK4 no LMDE 7."
    info "Comum Cinnamon X11: gestos nativos de touchpad (Touchégg + xdotool, se formato suportado)."
    info "Comum Cinnamon X11: historico da area de transferencia (CopyQ, Win+V)."
  fi
  if (( WITH_VISUAL_PRESETS )); then
    case "$DESKTOP_KIND" in
      cinnamon) info "Presets Cinnamon integrados." ;;
      kde) info "Presets opcionais KDE (somente registra, nao aplica; baixa temas de terceiros)." ;;
      *) info "Presets visuais indisponiveis; desktop preservado." ;;
    esac
  fi
  case "$DISTRO_FAMILY" in
    pacman) info "Instalacao real: confirmacao, backup, Pacman -Syu completo e revisao interativa de conflitos." ;;
    apt) info "Instalacao real: backup, simulacao APT e bloqueio de remocoes; configuracoes de pacotes preservadas no modo automatico." ;;
    *) info "Instalacao real: preflight RPM e bloqueio de remocoes sem allowerasing." ;;
  esac
  info "Pacotes candidatos serao verificados durante instalacao real; nenhuma fonte externa de outra versao sera aplicada."
  exit 0
fi

[[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash. Use bash install.sh."
require_cmd sudo
case "$DISTRO_FAMILY" in
  apt) require_cmd apt-get; require_cmd dpkg-query; require_cmd apt-cache ;;
  pacman) require_cmd pacman ;;
  dnf) require_cmd dnf; require_cmd rpm ;;
  zypper) require_cmd zypper; require_cmd rpm ;;
esac
require_cmd tee
if [[ "$PROFILE" != dev ]] && (( ! VISUAL_ALLOWED )); then
  warn "Sessao visual incompatível ou inacessivel; os recursos comuns e de desenvolvimento serao instalados sem aplicar dock/tema. Premium ficara parcial."
fi
confirm "Instalar o perfil $PROFILE no sistema $DISTRO_NAME e configurar inicio manual dos opcionais? Containers automaticos podem nao iniciar no boot." ||
  die "Instalacao cancelada pelo usuario."
sudo -v || die "Nao foi possivel obter permissao administrativa."

umask 077
prepare_state
if [[ "$DESKTOP_KIND" == kde ]] && (( VISUAL_ALLOWED )); then backup_kde; fi

# Registra etapas separadamente. Um "full" so e concluido quando os dois
# componentes (dev e premium) foram realmente executados e verificados.
REQUESTED_INSTALL="$PROFILE"
VISUAL_SKIPPED=0
if [[ "$PROFILE" != dev ]] && (( ! VISUAL_ALLOWED )); then VISUAL_SKIPPED=1; fi
ACTIVE_STEP=""
REQUESTED_EXTRAS="$(install_status_requested_extras)"
install_failure_record() {
  local code="$1"
  if (( code != 0 )) && [[ -n "$ACTIVE_STEP" ]]; then
    install_status_write "$ACTIVE_STEP" falhou \
      "$([[ "$ACTIVE_STEP" == dev ]] && printf '%s' "$REQUESTED_EXTRAS" || printf '%s' none)" \
      instalador "Etapa interrompida; consulte o log $LOG_FILE" ||
      warn "Nao foi possivel registrar falha da etapa $ACTIVE_STEP."
    if [[ "$REQUESTED_INSTALL" == full ]]; then
      install_status_write full falhou "$REQUESTED_EXTRAS" instalador \
        "Instalacao interrompida; consulte o log $LOG_FILE" ||
        warn "Nao foi possivel registrar a falha do Full."
    fi
  fi
}
trap 'install_failure_record "$?"' EXIT

record_install_step() {
  local step="$1" extras="none" status
  [[ "$step" != dev ]] || extras="$REQUESTED_EXTRAS"
  if install_status_check "$step" "$extras"; then
    status=concluido
    info "Verificacao $step: $INSTALL_STATUS_PRESENT/$INSTALL_STATUS_TOTAL pacotes presentes."
  else
    status=parcial
    warn "Verificacao $step: ausentes $INSTALL_STATUS_MISSING."
  fi
  install_status_write "$step" "$status" "$extras" instalador "$INSTALL_STATUS_MISSING" ||
    die "Nao foi possivel registrar o status de $step."
  info "Status registrado: $step=$status."
}
run_install_step() {
  local step="$1"
  ACTIVE_STEP="$step"
  if [[ "$step" == dev ]]; then
    setup_developer
    (setup_requested_browsers) || warn "Navegadores opcionais incompletos; consulte --verify-profile."
  else
    if (( ! VISUAL_ALLOWED )); then
      warn "Premium visual ignorado por incompatibilidade da sessao."
    elif (( CINNAMON_BACKEND )); then
      package_install_optional "Premium Cinnamon" plank papirus-icon-theme dconf-cli python3 curl ca-certificates
      if command -v plank >/dev/null && command -v dconf >/dev/null; then
        if ! bash "$PROJECT_ROOT/scripts/perfis-cinnamon.sh" aplicar cinnamon-macos; then
          VISUAL_SKIPPED=1
          warn "Visual Cinnamon parcial; veja o log e execute scripts/perfis-cinnamon.sh dock on apos corrigir a causa."
        fi
      else
        VISUAL_SKIPPED=1
        warn "Plank/dconf indisponivel; perfil Cinnamon nao aplicado."
      fi
    else
      setup_premium
    fi
  fi
  # Registro inicial: os pacotes comuns serao conferidos novamente ao final.
  record_install_step "$step"
  ACTIVE_STEP=""
}
if [[ "$PROFILE" == dev || "$PROFILE" == full ]]; then
  run_install_step dev
fi
if [[ "$PROFILE" == premium || "$PROFILE" == full ]]; then
  run_install_step premium
fi
# Esta etapa instala fontes e Flatpak; os registros sao atualizados ao final.
ACTIVE_STEP="$REQUESTED_INSTALL"
setup_common_desktop
setup_system_tools
setup_dotnet10
setup_php_dev
if [[ "$PROFILE" == dev || "$PROFILE" == full ]]; then
  setup_dev_ai_tools
  setup_google_dev_tools
  if [[ "$DESKTOP_KIND" != other ]]; then setup_lm_studio; fi
fi
if [[ "$PROFILE" == full && "$DESKTOP_KIND" == kde ]] && (( VISUAL_ALLOWED )); then
  setup_full_visual
fi
if (( WITH_VISUAL_PRESETS && VISUAL_ALLOWED )) && [[ "$DESKTOP_KIND" == kde ]]; then
  confirm "Baixar e registrar os presets KDE, incluindo Windows 11? O Layan executa o instalador do projeto terceiro como usuario normal." ||
    die "Instalacao de presets cancelada."
  bash "$PROJECT_ROOT/scripts/catalogo-visual-kde.sh" instalar-todos ||
    die "Falha ao registrar um ou mais presets visuais; consulte o log."
fi
apply_lean_startup || warn "Inicializacao manual parcial; consulte o log e execute --lean-startup para revisar."
if [[ "$PROFILE" == dev || "$PROFILE" == full ]]; then
  record_install_step dev
fi
if [[ "$PROFILE" == premium || "$PROFILE" == full ]]; then
  record_install_step premium
fi
if [[ "$PROFILE" == full ]]; then
  if install_status_check full "$REQUESTED_EXTRAS"; then
    full_status=concluido
  else
    full_status=parcial
  fi
  install_status_write full "$full_status" "$REQUESTED_EXTRAS" instalador \
    "$INSTALL_STATUS_MISSING" ||
    die "Falha ao registrar Full."
  info "Status registrado: full=$full_status."
fi
ACTIVE_STEP=""
trap - EXIT
info "Etapas finalizadas. Consulte: bash install.sh --status"
if (( CINNAMON_BACKEND )); then
  info "Perfis: bash scripts/perfis-cinnamon.sh listar"
elif [[ "$DESKTOP_KIND" == kde ]]; then
  info "Para alternar a barra: bash scripts/perfis-kde.sh listar"
fi
info "Faca logout/login se a sessao ainda nao refletir as novas configuracoes."

