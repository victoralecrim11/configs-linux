#!/usr/bin/env bash
# Orquestra os perfis de instalação: interpreta opções, identifica a distro e a sessão, simula,
# executa módulos e registra o resultado. Não deve rodar como root.
# Linux Hybrid Installer 4.0: instalacao adaptativa APT/Pacman/DNF/Zypper.
set -Eeuo pipefail

# Resolve a raiz do repositório mesmo fora do diretório atual.
PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/platform.sh
source "$PROJECT_ROOT/lib/platform.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$PROJECT_ROOT/lib/profile-policy.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$PROJECT_ROOT/lib/isolated-dev.sh"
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
# Módulo de VPN Cloudflare, somente sob solicitação.
source "$PROJECT_ROOT/lib/warp.sh"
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
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$PROJECT_ROOT/lib/kde-dark.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$PROJECT_ROOT/lib/system-tools.sh"
# Compatibilidade Windows em módulos opcionais, sem iniciar aplicações.
source "$PROJECT_ROOT/lib/windows-compat.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$PROJECT_ROOT/lib/xfce-magic-lamp.sh"

# Simulação: se 1, não faz instalações ou escritas.
DRY_RUN=0
# Consentimento explícito para ações que aceitam --yes.
YES=0
# Mantém perguntas do perfil quando solicitado.
INTERACTIVE=0
# Autoriza as etapas documentadas do perfil selecionado; não controla diálogos externos.
PROFILE_AUTOMATIC=0
# Perfil de instalação; vazio até a seleção da CLI ou do menu.
PROFILE=""
# Inclui também Node.js/npm da distro, além de NVM.
WITH_NODE=0
# Solicita Nix multiusuário; não é instalado pela base clean.
WITH_NIX=0
# Inclui SDK .NET 11 adicional no HOME.
WITH_DOTNET11=0
# Seleciona SDKs/compiladores e stack PHP nativos.
WITH_NATIVE_STACK=0
# Seleciona ferramentas de IA, IDEs e SDKs Google.
WITH_AI=0
# Inclui VirtualBox se o backend permitir.
WITH_VIRTUALBOX=0
# Inclui ferramentas de busca, hardware, Wine e diagnóstico.
WITH_SYSTEM_TOOLS=0
# Wine, Winetricks e Bottles; jogos ficam separados.
WITH_WINDOWS_APPS=0
WITH_WINDOWS_GAMES=0
# Inclui Whatsie via Flatpak.
WITH_WHATSIE=0
# WARP altera a rede apenas quando o usuário conecta; nunca integra a base/all-tools.
WITH_WARP=0
WARP_ONLY=0
# Ativa o conjunto amplo de extras legados; Nix continua opt-in.
WITH_ALL_TOOLS=0
# Seleciona Engine, Compose e Buildx.
WITH_DOCKER=0
# Seleciona Docker Desktop, sujeito a requisitos próprios.
WITH_DOCKER_DESKTOP=0
# Modo isolado Docker, sem executar um perfil inteiro.
DOCKER_ONLY=0
# Modo isolado VirtualBox.
VIRTUALBOX_ONLY=0
# Modo isolado de ferramentas de sistema.
TOOLS_ONLY=0
# Operação isolada de diagnóstico ou otimização de RAM.
RAM_MODE=""
# Executa apenas a política de início manual.
LEAN_STARTUP_ONLY=0
# Executa somente a correção dos botões Cinnamon/GTK.
FIX_WINDOW_BUTTONS=0
# Ação on/off/status do efeito Compiz no Mint XFCE.
XFCE_MAGIC_LAMP=""
# Ação icons/labels/restore/status da lista de janelas XFCE.
XFCE_TASKBAR=""
# Restaura o snapshot visual registrado, sem remover programas.
RESTORE_DESKTOP=0
# Seleciona SDK/runtime .NET nativo em vez da cópia no HOME.
WITH_DOTNET=0
# Inclui o editor VS Code opcional.
WITH_VSCODE=0
# Inclui a IDE JetBrains Rider como extra, sem autostart.
WITH_RIDER=0
# IDE Eclipse Theia e toolchain Java opcionais.
WITH_THEIA=0
# Solicita Google Chrome.
WITH_CHROME=0
# Solicita Microsoft Edge.
WITH_EDGE=0
# Instala somente os navegadores solicitados.
BROWSERS_ONLY=0
# Registra presets KDE opcionais sem ativá-los.
WITH_VISUAL_PRESETS=0
# Mostra a plataforma detectada e encerra sem instalar.
DETECT_ONLY=0
# Consulta se a sessão gráfica suporta o perfil visual.
CHECK_SESSION=0
# Consulta os registros de instalação; não confundir com presets visuais.
LIST_PROFILES=0
# Perfil cujo inventário será auditado sem instalar.
VERIFY_PROFILE=""
# Fonte de dados da plataforma; fixtures alternativas só são permitidas em simulação.
OS_RELEASE_FILE="/etc/os-release"

# Exibe a interface pública de flags; mantenha a lista sincronizada com o parser abaixo.
help_text() {
  cat <<'HELP'
Linux Hybrid Setup 4.0
Uso: bash install.sh [--profile premium|dev-fullstack|full] [opcoes]
  --profile premium   KDE + Krema ou Cinnamon + Plank (alias: visual)
  --profile dev-fullstack  NVM, Mise, SDK .NET 10 no HOME, Git, Python 3 e Distrobox/Podman (alias: dev)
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
  --with-docker       Docker Engine + Compose + Buildx (opcional)
  --with-nix          Nix oficial multiusuario (opt-in: /nix e daemon)
  --with-native-stack  Compiladores/Java/Maven/Python pip no Dev/Full; PHP e .NET nativos
  --with-ai           CLIs IA, Desktop Commander, SDKs Google e apps Dev/IA
  --with-virtualbox   VirtualBox e drivers (opcional)
  --with-system-tools  Busca, hardware, diagnostico e Wine
  --with-windows-apps  Wine, Winetricks e Bottles (desktop x86_64)
  --with-windows-games  Lutris e Heroic via Flatpak (desktop x86_64)
  --with-whatsie      Whatsie via Flatpak
  --with-warp         Cloudflare WARP oficial (opt-in, todos os perfis)
  --warp-only         Instalar apenas WARP, sem aplicar perfil
  --with-all-tools    Conjunto amplo anterior + Rider/Theia e compatibilidade Windows em desktop (jogos, WARP e Nix opt-in)
  --with-docker-desktop  Incluir Docker Desktop (opcional, exige KVM/x86_64)
  --docker-only       Instalar somente Docker; combine com --with-docker-desktop
  --virtualbox-only   Instalar somente VirtualBox
  --tools-only        Instalar somente ferramentas de busca/hardware/diagnostico
  --xfce-taskbar icons|labels|restore|status  Configurar rotulos da barra de tarefas XFCE
  --xfce-magic-lamp on|off|status  Magic Lamp opcional no Mint XFCE X11 (Compiz)
  --restore-desktop   Restaurar backup visual do desktop ativo (nao desinstala pacotes)
  --fix-window-buttons  Corrigir botoes de janela Cinnamon/GTK sem reinstalar
  --lean-startup      Aplicar inicio manual de apps/servicos opcionais (sem reinstalar)
  --diagnose-ram      Relatorio somente leitura de RAM, boot e autostart
  --optimize-ram      Revisar RAM e desabilitar grupo opcional no boot, com confirmacao
  --with-dotnet11     SDK .NET 11 STS no HOME (adicional, Dev/Full)
  --with-dotnet       Usar .NET 10 nativo em vez do SDK no HOME
  --with-vscode       Incluir VS Code
  --with-rider        Incluir JetBrains Rider no HOME
  --with-theia        Incluir Eclipse Theia (x86_64), JDK 21 e Maven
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

# Consome as opções, verifica argumentos e avança com shift sem instalar nada.
while (($#)); do
  # Seleciona a implementação aplicável ao valor de "$1"; os demais casos seguem os seus próprios
  # caminhos.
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
    --with-nix) WITH_NIX=1; shift ;;
    --with-dotnet11) WITH_DOTNET11=1; shift ;;
    --with-native-stack) WITH_NATIVE_STACK=1; shift ;;
    --with-ai) WITH_AI=1; shift ;;
    --with-virtualbox) WITH_VIRTUALBOX=1; shift ;;
    --with-system-tools) WITH_SYSTEM_TOOLS=1; shift ;;
    --with-windows-apps) WITH_WINDOWS_APPS=1; shift ;;
    --with-windows-games) WITH_WINDOWS_GAMES=1; shift ;;
    --with-whatsie) WITH_WHATSIE=1; shift ;;
    --with-warp) WITH_WARP=1; shift ;;
    --warp-only) WARP_ONLY=1; shift ;;
    --with-all-tools) WITH_ALL_TOOLS=1; shift ;;
    --with-docker) WITH_DOCKER=1; shift ;;
    --with-docker-desktop) WITH_DOCKER_DESKTOP=1; shift ;;
    --docker-only) DOCKER_ONLY=1; shift ;;
    --virtualbox-only) VIRTUALBOX_ONLY=1; shift ;;
    --tools-only) TOOLS_ONLY=1; shift ;;
    --lean-startup) LEAN_STARTUP_ONLY=1; shift ;;
    --fix-window-buttons) FIX_WINDOW_BUTTONS=1; shift ;;
    --restore-desktop) RESTORE_DESKTOP=1; shift ;;
    --xfce-taskbar)
      (($#>=2)) || die "Falta icons|labels|restore|status."
      # Barreira de segurança: condições inválidas encerram a operação antes das próximas
      # alterações.
      [[ -z "$XFCE_TASKBAR" ]] || die "Modo barra XFCE duplicado."
      # Seleciona a implementação aplicável ao valor de "$2"; os demais casos seguem os seus
      # próprios caminhos.
      case "$2" in icons|labels|restore|status) XFCE_TASKBAR="$2" ;; *) die "Use icons|labels|restore|status." ;; esac
      shift 2 ;;
    --xfce-magic-lamp)
      (($#>=2)) || die "Falta on|off|status."
      # Barreira de segurança: condições inválidas encerram a operação antes das próximas
      # alterações.
      [[ -z "$XFCE_MAGIC_LAMP" ]] || die "Modo Magic Lamp duplicado."
      # Seleciona a implementação aplicável ao valor de "$2"; os demais casos seguem os seus
      # próprios caminhos.
      case "$2" in on|off|status) XFCE_MAGIC_LAMP="$2" ;; *) die "Use on|off|status." ;; esac
      shift 2 ;;
    --diagnose-ram) [[ -z "$RAM_MODE" ]] || die "Modo RAM duplicado."; RAM_MODE=diagnosticar; shift ;;
    --optimize-ram) [[ -z "$RAM_MODE" ]] || die "Modo RAM duplicado."; RAM_MODE=otimizar; shift ;;
    --with-dotnet) WITH_DOTNET=1; shift ;;
    --with-vscode) WITH_VSCODE=1; shift ;;
    --with-rider) WITH_RIDER=1; shift ;;
    --with-theia) WITH_THEIA=1; shift ;;
    --with-chrome) WITH_CHROME=1; shift ;;
    --with-edge) WITH_EDGE=1; shift ;;
    --browsers-only) BROWSERS_ONLY=1; shift ;;
    --with-visual-presets) WITH_VISUAL_PRESETS=1; shift ;;
    --os-release) (($#>=2)) || die "Falta caminho."; OS_RELEASE_FILE="$2"; shift 2 ;;
    -h|--help) help_text; exit 0 ;;
    *) die "Argumento desconhecido: $1. Execute --help." ;;
  esac
done

if (( WARP_ONLY )); then
  [[ -z "$PROFILE$VERIFY_PROFILE$RAM_MODE$XFCE_MAGIC_LAMP$XFCE_TASKBAR" ]] &&
    (( !WITH_WARP && !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !TOOLS_ONLY && !DOCKER_ONLY && !VIRTUALBOX_ONLY && !BROWSERS_ONLY && !LEAN_STARTUP_ONLY && !FIX_WINDOW_BUTTONS && !RESTORE_DESKTOP && !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE && !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS && !WITH_NIX && !WITH_DOTNET11 && !WITH_NATIVE_STACK && !WITH_AI && !WITH_VIRTUALBOX && !WITH_SYSTEM_TOOLS && !WITH_WHATSIE && !WITH_ALL_TOOLS && !WITH_RIDER && !WITH_THEIA && !WITH_WINDOWS_APPS && !WITH_WINDOWS_GAMES && !INTERACTIVE )) || die "--warp-only deve ser usado isoladamente."
fi

# New modular flags only apply to installation profiles, never silently to
# isolated modes or read-only commands.
if (( WITH_NIX || WITH_DOTNET11 || WITH_NATIVE_STACK || WITH_AI || WITH_VIRTUALBOX || WITH_SYSTEM_TOOLS || WITH_WHATSIE || WITH_ALL_TOOLS || WITH_RIDER || WITH_THEIA || WITH_WARP || WITH_WINDOWS_APPS || WITH_WINDOWS_GAMES )); then
  if (( DETECT_ONLY || CHECK_SESSION || LIST_PROFILES || TOOLS_ONLY || DOCKER_ONLY || VIRTUALBOX_ONLY || BROWSERS_ONLY || LEAN_STARTUP_ONLY || FIX_WINDOW_BUTTONS || RESTORE_DESKTOP )) ||
     [[ -n "$VERIFY_PROFILE$RAM_MODE$XFCE_MAGIC_LAMP$XFCE_TASKBAR" ]]; then
    die "Extras modulares exigem instalacao por perfil."
  fi
fi
if (( INTERACTIVE && YES )); then die "--interactive e --yes sao mutuamente exclusivos."; fi
if (( INTERACTIVE )) && { (( DETECT_ONLY || CHECK_SESSION || LIST_PROFILES || TOOLS_ONLY || DOCKER_ONLY || VIRTUALBOX_ONLY || BROWSERS_ONLY || LEAN_STARTUP_ONLY || FIX_WINDOW_BUTTONS )) || [[ -n "$VERIFY_PROFILE" || -n "$RAM_MODE" ]]; }; then
  die "--interactive e exclusivo da instalacao por perfil."
fi

if [[ "$OS_RELEASE_FILE" != "/etc/os-release" && "$DRY_RUN" -ne 1 ]]; then
  die "--os-release e exclusivo de --dry-run (na instalacao real usamos /etc/os-release)."
fi

# Delega a política de início manual ao Python; não para processos que estão em execução.
apply_lean_startup() {
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if ! command -v python3 >/dev/null; then
    warn "Inicializacao manual: Python 3 indisponivel; execute --lean-startup depois."
    return 1
  fi
  python3 "$PROJECT_ROOT/scripts/lean-startup.py" apply
}
# Despacho de restauração: só aceita modo isolado, identifica o desktop e usa o snapshot apropriado.
if (( RESTORE_DESKTOP )); then
  [[ -z "$PROFILE$VERIFY_PROFILE$RAM_MODE$XFCE_MAGIC_LAMP$XFCE_TASKBAR" ]] &&
    (( !YES && !INTERACTIVE && !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES &&
       !TOOLS_ONLY && !DOCKER_ONLY && !VIRTUALBOX_ONLY && !BROWSERS_ONLY && !LEAN_STARTUP_ONLY &&
       !FIX_WINDOW_BUTTONS && !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP &&
       !WITH_DOTNET && !WITH_VSCODE && !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) ||
    die "--restore-desktop deve ser usado isoladamente (aceita --dry-run)."
  restore_args=()
  # Se a simulação estiver ativa, mantém a operação sem escrita; não avance para a instalação real.
  if (( DRY_RUN )); then restore_args+=(--dry-run); fi
  # Seleciona a implementação aplicável ao valor de "$(detect_desktop)"; os demais casos seguem os
  # seus próprios caminhos.
  case "$(detect_desktop)" in
    cinnamon) exec bash "$PROJECT_ROOT/scripts/perfis-cinnamon.sh" restaurar-original "${restore_args[@]}" ;;
    xfce)
      # Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
      state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2"
      result=0
      bash "$PROJECT_ROOT/scripts/xfce-taskbar.sh" restore "${restore_args[@]}" || result=1
      # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
      if [[ -f "$state/xfce-magic-lamp.json" ]]; then
        args=(--xfce-magic-lamp off "${restore_args[@]}")
        # Se a simulação estiver ativa, mantém a operação sem escrita; não avance para a instalação
        # real.
        if (( DRY_RUN )); then args+=(--os-release "$OS_RELEASE_FILE"); fi
        bash "$PROJECT_ROOT/install.sh" "${args[@]}" || result=1
      fi
      if (( result )); then warn "Restauracao visual XFCE incompleta. Backups antigos ausentes nao podem ser reconstruidos."; fi
      exit "$result"
      ;;
    kde) die "KDE: use bash scripts/perfis-kde.sh restaurar-ultimo (ultimo snapshot visual, nao necessariamente o original)." ;;
    *) die "Restauracao visual automatica indisponivel neste desktop; nenhuma alteracao." ;;
  esac
fi
# Despacha a operação de rótulos XFCE sem percorrer os passos de instalação.
if [[ -n "$XFCE_TASKBAR" ]]; then
  [[ -z "$XFCE_MAGIC_LAMP" && -z "$PROFILE" && -z "$VERIFY_PROFILE" && -z "$RAM_MODE" ]] &&
    (( !YES && !INTERACTIVE && !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES &&
       !TOOLS_ONLY && !DOCKER_ONLY && !VIRTUALBOX_ONLY && !BROWSERS_ONLY && !LEAN_STARTUP_ONLY &&
       !FIX_WINDOW_BUTTONS && !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP &&
       !WITH_DOTNET && !WITH_VSCODE && !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) ||
    die "--xfce-taskbar deve ser usado isoladamente (aceita --dry-run)."
  taskbar_args=("$XFCE_TASKBAR")
  # Se a simulação estiver ativa, mantém a operação sem escrita; não avance para a instalação real.
  if (( DRY_RUN )); then taskbar_args+=(--dry-run); fi
  # Substitui o processo atual pela ferramenta delegada; repassa seus argumentos e código de saída.
  exec bash "$PROJECT_ROOT/scripts/xfce-taskbar.sh" "${taskbar_args[@]}"
fi
# Executa o módulo isolado Compiz; não combina com um perfil.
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
# Permite reparar os controles Cinnamon/GTK sem reaplicar todo o perfil.
if (( FIX_WINDOW_BUTTONS )); then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" && -z "$RAM_MODE" ]] &&
    (( !YES && !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !TOOLS_ONLY && !DOCKER_ONLY &&
       !VIRTUALBOX_ONLY && !BROWSERS_ONLY && !LEAN_STARTUP_ONLY && !WITH_NODE && !WITH_DOCKER &&
       !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE && !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) ||
    die "--fix-window-buttons deve ser usado isoladamente (aceita --dry-run)."
  # Se a simulação estiver ativa, mantém a operação sem escrita; não avance para a instalação real.
  if (( DRY_RUN )); then
    info "SIMULACAO: sincronizar botoes do Cinnamon, GNOME/GTK, tema escuro e corrigir contraste GTK4 no LMDE 7; sem alteracoes."
    exit 0
  fi
  # Substitui o processo atual pela ferramenta delegada; repassa seus argumentos e código de saída.
  exec bash "$PROJECT_ROOT/scripts/botoes-cinnamon.sh" --apply
fi
# Permite revisar ou aplicar a política de autostart separadamente.
if (( LEAN_STARTUP_ONLY )); then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" && -z "$RAM_MODE" ]] &&
    (( !YES && !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !TOOLS_ONLY && !DOCKER_ONLY &&
       !VIRTUALBOX_ONLY && !BROWSERS_ONLY && !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP &&
       !WITH_DOTNET && !WITH_VSCODE && !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) ||
    die "--lean-startup deve ser usado isoladamente (aceita --dry-run)."
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  require_cmd python3
  # Se a simulação estiver ativa, mantém a operação sem escrita; não avance para a instalação real.
  if (( DRY_RUN )); then exec python3 "$PROJECT_ROOT/scripts/lean-startup.py" plan; fi
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  python3 "$PROJECT_ROOT/scripts/lean-startup.py" plan
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Aplicar inicio manual de aplicativos e servicos opcionais? Containers e Nix podem exigir inicio manual apos o boot." ||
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

# Separa o relatório de RAM da instalação isolada de ferramentas.
if (( TOOLS_ONLY )) || [[ -n "$RAM_MODE" ]]; then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" ]] &&
    (( !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !DOCKER_ONLY && !VIRTUALBOX_ONLY && !BROWSERS_ONLY &&
       !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE &&
       !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) || die "Modo de ferramentas/RAM deve ser usado isoladamente."
  if [[ -n "$RAM_MODE" ]]; then
    # Verifica a expressão numérica antes de entrar nas próximas etapas.
    (( !TOOLS_ONLY && !YES )) || die "Modo RAM nao aceita --tools-only nem --yes."
    # Se a simulação estiver ativa, mantém a operação sem escrita; não avance para a instalação
    # real.
    if (( DRY_RUN )) && [[ "$RAM_MODE" == otimizar ]]; then
      # Substitui o processo atual pela ferramenta delegada; repassa seus argumentos e código de
      # saída.
      exec bash "$PROJECT_ROOT/scripts/diagnostico-ram.sh" otimizar --dry-run
    fi
    # Substitui o processo atual pela ferramenta delegada; repassa seus argumentos e código de
    # saída.
    exec bash "$PROJECT_ROOT/scripts/diagnostico-ram.sh" "$RAM_MODE"
  fi
  # Verifica a expressão numérica antes de entrar nas próximas etapas.
  (( PLATFORM_OK )) || die "Gerenciador de pacotes nao reconhecido."
  system_tools_plan
  # Verifica a expressão numérica antes de entrar nas próximas etapas.
  (( !DRY_RUN )) || exit 0
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  require_cmd sudo
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Instalar somente ferramentas de sistema?" || die "Instalacao cancelada."
  # Solicita/renova a autenticação sudo antes das ações administrativas necessárias.
  sudo -v || die "Autenticacao administrativa falhou."
  setup_system_tools
  missing_tools=()
  # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
  while IFS= read -r pkg; do
    has_package "$pkg" || missing_tools+=("$pkg")
  done < <(system_tools_packages)
  # Verifica a expressão numérica antes de entrar nas próximas etapas.
  (( ${#missing_tools[@]} == 0 )) || die "Ferramentas ausentes: ${missing_tools[*]}"
  exit 0
fi

# Valida o modo isolado, imprime o plano e só instala após consentimento.
if (( VIRTUALBOX_ONLY )); then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" ]] &&
    (( !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !DOCKER_ONLY && !BROWSERS_ONLY &&
       !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE &&
       !WITH_CHROME && !WITH_EDGE && !WITH_VISUAL_PRESETS )) || die "--virtualbox-only deve ser usado isoladamente."
  # Verifica a expressão numérica antes de entrar nas próximas etapas.
  (( PLATFORM_OK )) || die "Gerenciador de pacotes nao reconhecido."
  virtualbox_plan
  # Verifica a expressão numérica antes de entrar nas próximas etapas.
  (( !DRY_RUN )) || exit 0
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  require_cmd sudo
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Instalar somente VirtualBox?" || die "Instalacao cancelada."
  # Solicita/renova a autenticação sudo antes das ações administrativas necessárias.
  sudo -v || die "Autenticacao administrativa falhou."
  setup_virtualbox
  apply_lean_startup
  exit $?
fi

if (( DETECT_ONLY )); then exit 0; fi
# Retorna o inventário local imediatamente, sem executar etapas de instalação.
if (( LIST_PROFILES )); then
  install_status_display
  exit 0
fi
# Recupera os extras registrados para comparar com o sistema real.
if [[ -n "$VERIFY_PROFILE" ]]; then
  # Seleciona a implementação aplicável ao valor de "$VERIFY_PROFILE"; os demais casos seguem os
  # seus próprios caminhos.
  case "$VERIFY_PROFILE" in premium|dev|dev-fullstack|full) ;; *) die "Perfil invalido em --verify-profile." ;; esac
  [[ "$VERIFY_PROFILE" != dev-fullstack ]] || VERIFY_PROFILE=dev
  record_file="$(install_status_root)/$VERIFY_PROFILE.state"
  prior_extras="$(profile_record_extras "$record_file")"
  install_status_verify "$VERIFY_PROFILE" "${prior_extras:-none}"
  exit $?
fi
# Consulta as capacidades da sessão, não altera seu estado.
if (( CHECK_SESSION )); then
  print_graphical_diagnostics
  # Seleciona a implementação aplicável ao valor de "$DESKTOP_KIND"; os demais casos seguem os seus
  # próprios caminhos.
  case "$DESKTOP_KIND" in
    cinnamon)
      # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
      if cinnamon_session_ok; then info "Sessao Cinnamon X11 acessivel."; exit 0; fi
      warn "Premium Cinnamon exige sessao Cinnamon X11 (nao Wayland). Escolha Cinnamon na tela de login e abra o terminal." ;;
    kde)
      # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
      if kde_wayland_session_ok; then info "Sessao KDE Plasma Wayland acessivel para o instalador."; exit 0; fi ;;
  esac
  warn "A instalacao Premium nao deve continuar neste shell; Dev Fullstack continua disponivel."
  exit 1
fi
# Verifica a expressão numérica antes de entrar nas próximas etapas.
(( PLATFORM_OK )) || die "Gerenciador de pacotes nao reconhecido; este instalador requer APT, Pacman, DNF ou Zypper."

if (( WARP_ONLY )); then
  warp_plan
  (( !DRY_RUN )) || exit 0
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  require_cmd sudo
  setup_warp
  exit $?
fi

# Seleciona exclusivamente o módulo Docker, com plano e confirmação.
if (( DOCKER_ONLY )); then
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -z "$PROFILE" ]] && (( !BROWSERS_ONLY && !WITH_NODE && !WITH_VSCODE && !WITH_DOTNET && !WITH_VISUAL_PRESETS && !WITH_CHROME && !WITH_EDGE )) || die "--docker-only nao aceita perfil nem outros extras."
  docker_plan
  # Verifica a expressão numérica antes de entrar nas próximas etapas.
  (( !DRY_RUN )) || exit 0
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  require_cmd sudo
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Instalar somente Docker e os componentes selecionados?" || die "Instalacao cancelada."
  # Solicita/renova a autenticação sudo antes das ações administrativas necessárias.
  sudo -v || die "Autenticacao administrativa falhou."
  setup_docker
  apply_lean_startup
  exit $?
fi

# Instala só os navegadores selecionados e aplica a política de início manual.
if (( BROWSERS_ONLY )); then
  # Verifica a expressão numérica antes de entrar nas próximas etapas.
  (( WITH_CHROME || WITH_EDGE )) || die "--browsers-only exige --with-chrome e/ou --with-edge."
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -z "$PROFILE" ]] && (( !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_VSCODE && !WITH_DOTNET && !WITH_VISUAL_PRESETS )) || die "--browsers-only nao aceita perfil nem outros extras."
  browser_plan
  # Verifica a expressão numérica antes de entrar nas próximas etapas.
  (( !DRY_RUN )) || exit 0
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  require_cmd sudo
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Instalar somente os navegadores selecionados?" || die "Instalacao cancelada."
  # Solicita/renova a autenticação sudo antes das ações administrativas necessárias.
  sudo -v || die "Autenticacao administrativa falhou."
  setup_requested_browsers
  apply_lean_startup
  exit $?
fi

# Sem flag de perfil, usa default apenas no dry-run ou solicita escolha em um terminal.
if [[ -z "$PROFILE" ]]; then
  # Se a simulação estiver ativa, mantém a operação sem escrita; não avance para a instalação real.
  if (( DRY_RUN )); then
    PROFILE="$([[ "$DISTRO_BACKEND" == lmde ]] && printf dev || printf full)"
  else
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ -t 0 ]] || die "Informe --profile premium|dev-fullstack|full em execucao nao interativa."
    printf '\nEscolha o perfil:\n  1) Premium (visual KDE + Krema)\n  2) Dev Fullstack\n  3) Full (ambos)\n'
    # Lê o valor/registro sem interpretar escapes de barra invertida.
    read -r -p 'Opcao [1/2/3]: ' escolha
    # Seleciona a implementação aplicável ao valor de "$escolha"; os demais casos seguem os seus
    # próprios caminhos.
    case "$escolha" in 1) PROFILE=premium ;; 2) PROFILE=dev-fullstack ;; 3) PROFILE=full ;; *) die "Opcao invalida." ;; esac
  fi
fi
[[ "$PROFILE" != "visual" ]] || PROFILE="premium"
# Mantem "dev" como identificador interno para preservar registros dev.state antigos.
[[ "$PROFILE" != "dev-fullstack" ]] || PROFILE="dev"
# Seleciona a implementação aplicável ao valor de "$PROFILE"; os demais casos seguem os seus
# próprios caminhos.
case "$PROFILE" in premium|dev|full) ;; *) die "Perfil invalido: $PROFILE" ;; esac
# A decisão visual depende da sessão em execução, não apenas da distribuição.
CINNAMON_BACKEND=0
# Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
if [[ "$DESKTOP_KIND" == cinnamon ]]; then CINNAMON_BACKEND=1; fi
# A autorização visual exige as dependências e o acesso da sessão gráfica apropriada.
VISUAL_ALLOWED=0
# Seleciona a implementação aplicável ao valor de "$DESKTOP_KIND"; os demais casos seguem os seus
# próprios caminhos.
case "$DESKTOP_KIND" in
  cinnamon) if cinnamon_session_ok; then VISUAL_ALLOWED=1; fi ;;
  kde) if kde_wayland_session_ok && command -v kwriteconfig6 >/dev/null && command -v plasmashell >/dev/null &&
    [[ -s "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" ]]; then VISUAL_ALLOWED=1; fi ;;
esac

# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if [[ "$PROFILE" == premium ]] && (( WITH_NODE || WITH_DOCKER || WITH_DOCKER_DESKTOP || WITH_VSCODE || WITH_RIDER || WITH_THEIA || WITH_CHROME || WITH_EDGE || WITH_NIX || WITH_DOTNET11 || WITH_AI || WITH_VIRTUALBOX )); then
  die "Extras de desenvolvimento exigem --profile dev-fullstack ou --profile full."
fi
# Serializa os módulos solicitados para evitar divergência entre plano, instalação e status.
if (( WITH_WINDOWS_APPS || WITH_WINDOWS_GAMES )) && ! windows_compat_supported; then
  die "Compatibilidade Windows: requer desktop reconhecido e arquitetura x86_64."
fi
REQUESTED_EXTRAS="$(install_status_requested_extras)"
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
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
# Se a simulação estiver ativa, mantém a operação sem escrita; não avance para a instalação real.
if (( DRY_RUN )); then
  info "SIMULACAO: nenhuma alteracao sera aplicada."
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "$DESKTOP_KIND" == kde || "$DESKTOP_KIND" == cinnamon ]]; then info "Tema escuro padrao em todos os perfis graficos suportados."; fi
  info "Inicializacao manual: aplicativos opcionais, Docker/containerd, Nix e servicos dev conhecidos; dock gerenciada Cinnamon, CopyQ, Touchegg e servicos essenciais preservados."
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if [[ "$PROFILE" != dev ]]; then
    # Seleciona a implementação aplicável ao valor de "$DESKTOP_KIND"; os demais casos seguem os
    # seus próprios caminhos.
    case "$DESKTOP_KIND" in
      cinnamon) info "Premium Cinnamon: Plank, Magic Lamp via Cinnamon Spices, Papirus, painel e dock (requer X11)." ;;
      kde)
        info "Premium: Papirus, Breeze Dark, wallpaper, painel e Krema (requer Plasma 6/Wayland)."
        # Seleciona a implementação aplicável ao valor de "$DISTRO_BACKEND"; os demais casos seguem
        # os seus próprios caminhos.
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
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if [[ "$PROFILE" != premium ]]; then
    info "Dev Fullstack: Git, Python 3, NVM/Node.js LTS e Mise no HOME (sem runtimes Mise globais)."
    # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
    if ! profile_has "$REQUESTED_EXTRAS" dotnet; then
      info "SDK .NET 10 LTS no HOME (inclui runtimes .NET e ASP.NET Core); reutiliza SDK existente; sem feed Microsoft."
    fi
    # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
    if profile_has "$REQUESTED_EXTRAS" dotnet11; then info "SDK .NET 11 STS no HOME (adicional, inclui runtimes)."; fi
    # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
    if profile_has "$REQUESTED_EXTRAS" ai; then
      info "Ferramentas: Claude Code, Codex CLI, OpenClaude, Desktop Commander (local/remote, sem pareamento), OpenCode, Gemini, agy, SDKs Google; apps graficos conforme desktop."
    fi
    # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
    if profile_has "$REQUESTED_EXTRAS" nix; then
      info "Nix: instalador oficial multiusuario, /nix, daemon systemd e flakes; sem instalar pacotes globais."
    fi
    # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
    if profile_has "$REQUESTED_EXTRAS" vscode; then info "VS Code (opcional)."; fi
    if profile_has "$REQUESTED_EXTRAS" rider; then info "JetBrains Rider: tarball oficial no HOME, SHA-256, sem autostart."; fi
    if profile_has "$REQUESTED_EXTRAS" theia; then info "Eclipse Theia: AppImage oficial x86_64 no HOME, SHA-512, JDK 21 e Maven, sem autostart."; fi
    # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
    if profile_has "$REQUESTED_EXTRAS" docker; then docker_plan; fi
    # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
    if profile_has "$REQUESTED_EXTRAS" virtualbox; then virtualbox_plan; fi
    info "Distrobox + Podman: pacotes nativos quando disponiveis; sem criar containers ou habilitar servicos."
    browser_plan
    info "Catalogo Developer: $(developer_packages "$REQUESTED_EXTRAS" | while IFS= read -r pkg; do package_resolve "$pkg"; done | paste -sd ' ' -)"
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$REQUESTED_EXTRAS" warp; then warp_plan; fi
  if profile_has "$REQUESTED_EXTRAS" system-tools; then system_tools_plan; fi
  windows_compat_plan "$REQUESTED_EXTRAS"
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$REQUESTED_EXTRAS" native-stack; then info "PHP CLI, Composer e extensoes Laravel (stack nativa opcional)."; fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$REQUESTED_EXTRAS" dotnet; then
    info ".NET SDK 10, .NET Runtime 10 e ASP.NET Core Runtime 10 (opcional)."
    # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
    if [[ "$DISTRO_BACKEND" == debian && "$DISTRO_VERSION" =~ ^13(\.|$) || "$DISTRO_BACKEND" == lmde && "$DISTRO_VERSION" =~ ^7(\.|$) ]]; then
      info "Dotnet: pacote oficial packages-microsoft-prod.deb se necessario, conforme modo de confirmacao."
    fi
  fi
  info "Modulos solicitados: $REQUESTED_EXTRAS. Nenhum pacote existente sera removido."
  # Seleciona a implementação aplicável ao valor de "$DESKTOP_KIND:$DISTRO_BACKEND"; os demais casos
  # seguem os seus próprios caminhos.
  case "$DESKTOP_KIND:$DISTRO_BACKEND" in
    other:*) info "Comum: fontes, Flatpak e Flathub; sem ajustes graficos." ;;
    *:mint|*:lmde) info "Comum: fontes, Flatpak, Mint Software Manager e Flathub." ;;
    *:cachyos) info "Comum: fontes, Flatpak, CachyOS Package Installer e Flathub." ;;
    kde:*) info "Comum: fontes, Flatpak, Discover e Flathub." ;;
    gnome:*) info "Comum: fontes, Flatpak, GNOME Software e Flathub." ;;
    *) info "Comum: fontes, Flatpak e Flathub; preservar desktop atual." ;;
  esac
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if [[ "$DESKTOP_KIND" != other ]] && profile_has "$REQUESTED_EXTRAS" whatsie; then
    info "Opcional em desktop: Whatsie (com.ktechpit.whatsie, Flathub); sem autostart/login."
  fi
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "$DESKTOP_KIND" == xfce ]]; then
    info "Comum XFCE: barra nativa com somente icones (sem rotulos); preservar layout e agrupamento."
  fi
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "$DESKTOP_KIND" == cinnamon ]]; then
    info "Comum Cinnamon X11: botoes minimizar, maximizar e fechar no lado direito; sincronizar GTK, tema escuro padrao e contraste GTK4 no LMDE 7."
    info "Comum Cinnamon X11: gestos nativos de touchpad (Touchégg + xdotool, se formato suportado)."
    info "Comum Cinnamon X11: historico da area de transferencia (CopyQ, Win+V)."
  fi
  if (( WITH_VISUAL_PRESETS )); then
    # Seleciona a implementação aplicável ao valor de "$DESKTOP_KIND"; os demais casos seguem os
    # seus próprios caminhos.
    case "$DESKTOP_KIND" in
      cinnamon) info "Presets Cinnamon integrados." ;;
      kde) info "Presets opcionais KDE (somente registra, nao aplica; baixa temas de terceiros)." ;;
      *) info "Presets visuais indisponiveis; desktop preservado." ;;
    esac
  fi
  # Seleciona a implementação aplicável ao valor de "$DISTRO_FAMILY"; os demais casos seguem os seus
  # próprios caminhos.
  case "$DISTRO_FAMILY" in
    pacman) info "Instalacao real: confirmacao, backup, Pacman -Syu completo e revisao interativa de conflitos." ;;
    apt) info "Instalacao real: backup, simulacao APT e bloqueio de remocoes; configuracoes de pacotes preservadas no modo automatico." ;;
    *) info "Instalacao real: preflight RPM e bloqueio de remocoes sem allowerasing." ;;
  esac
  info "Pacotes candidatos serao verificados durante instalacao real; nenhuma fonte externa de outra versao sera aplicada."
  exit 0
fi

# Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
[[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash. Use bash install.sh."
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
require_cmd sudo
# Seleciona a implementação aplicável ao valor de "$DISTRO_FAMILY"; os demais casos seguem os seus
# próprios caminhos.
case "$DISTRO_FAMILY" in
  apt) require_cmd apt-get; require_cmd dpkg-query; require_cmd apt-cache ;;
  pacman) require_cmd pacman ;;
  dnf) require_cmd dnf; require_cmd rpm ;;
  zypper) require_cmd zypper; require_cmd rpm ;;
esac
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
require_cmd tee
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if [[ "$PROFILE" != dev ]] && (( ! VISUAL_ALLOWED )); then
  warn "Sessao visual incompatível ou inacessivel; os recursos comuns e de desenvolvimento serao instalados sem aplicar dock/tema. Premium ficara parcial."
fi
# Solicita autorização no modo apropriado antes de prosseguir com a alteração.
confirm "Instalar o perfil $PROFILE no sistema $DISTRO_NAME e configurar inicio manual dos opcionais? Containers e Nix podem exigir inicio manual apos o boot." ||
  die "Instalacao cancelada pelo usuario."
# Solicita/renova a autenticação sudo antes das ações administrativas necessárias.
sudo -v || die "Nao foi possivel obter permissao administrativa."

# Restringe as permissões padrão de arquivos de estado criados pelo processo.
umask 077
# A partir daqui há instalação real: grava logs e prepara backups por usuário.
prepare_state
# Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
if [[ "$DESKTOP_KIND" == kde ]] && (( VISUAL_ALLOWED )); then backup_kde; fi

# Registra etapas separadamente. Um "full" so e concluido quando os dois
# componentes (dev e premium) foram realmente executados e verificados.
REQUESTED_INSTALL="$PROFILE"
VISUAL_SKIPPED=0
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if [[ "$PROFILE" != dev ]] && (( ! VISUAL_ALLOWED )); then VISUAL_SKIPPED=1; fi
ACTIVE_STEP=""
# Trap de saída: se uma etapa falhou antes de concluir, marca seu registro e o Full como falhos.
install_failure_record() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local code="$1"
  if (( code != 0 )) && [[ -n "$ACTIVE_STEP" ]]; then
    install_status_write "$ACTIVE_STEP" falhou \
      "$REQUESTED_EXTRAS" \
      instalador "Etapa interrompida; consulte o log $LOG_FILE" ||
      warn "Nao foi possivel registrar falha da etapa $ACTIVE_STEP."
    if [[ "$REQUESTED_INSTALL" == full ]]; then
      install_status_write full falhou "$REQUESTED_EXTRAS" instalador \
        "Instalacao interrompida; consulte o log $LOG_FILE" ||
        warn "Nao foi possivel registrar a falha do Full."
    fi
  fi
}
# Garante o registro da etapa interrompida se o instalador sair antes do final.
trap 'install_failure_record "$?"' EXIT

# Verifica a presença dos componentes esperados antes de gravar concluído ou parcial; não presume
# sucesso pelo retorno da instalação.
record_install_step() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local step="$1" extras="$REQUESTED_EXTRAS" status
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
# Executa Dev ou Premium conforme o desktop, registra o resultado e separa falhas visuais de pacotes
# instalados.
run_install_step() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local step="$1"
  ACTIVE_STEP="$step"
  if [[ "$step" == dev ]]; then
    setup_developer "$REQUESTED_EXTRAS"
    (setup_requested_browsers) || warn "Navegadores opcionais incompletos; consulte --verify-profile."
  else
    if (( ! VISUAL_ALLOWED )); then
      warn "Premium visual ignorado por incompatibilidade da sessao."
    elif (( CINNAMON_BACKEND )); then
      package_install_optional "Premium Cinnamon" plank papirus-icon-theme dconf-cli python3 curl ca-certificates
      # Confere se a dependência/componente já existe antes de escolher a próxima ação.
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
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if [[ "$PROFILE" == dev || "$PROFILE" == full ]]; then
  run_install_step dev
fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if [[ "$PROFILE" == premium || "$PROFILE" == full ]]; then
  run_install_step premium
fi
# Esta etapa instala fontes e Flatpak; os registros sao atualizados ao final.
ACTIVE_STEP="$REQUESTED_INSTALL"
# Executa recursos comuns após Dev/Premium e antes de validar o resultado final.
setup_common_desktop "$REQUESTED_EXTRAS"
if profile_has "$REQUESTED_EXTRAS" warp; then setup_warp || warn "Cloudflare WARP incompleto; consulte --verify-profile."; fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if profile_has "$REQUESTED_EXTRAS" system-tools; then setup_system_tools; fi
# Flatpak/Flathub já foi preparado pelo módulo comum. Falhas são auditadas no inventário.
if profile_has "$REQUESTED_EXTRAS" windows-apps || profile_has "$REQUESTED_EXTRAS" windows-games; then
  setup_windows_compat "$REQUESTED_EXTRAS" || warn "Compatibilidade Windows incompleta; confira --verify-profile e o log."
fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if profile_has "$REQUESTED_EXTRAS" dotnet; then setup_dotnet10; fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if profile_has "$REQUESTED_EXTRAS" native-stack; then setup_php_dev; fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if [[ "$PROFILE" == dev || "$PROFILE" == full ]] && profile_has "$REQUESTED_EXTRAS" ai; then
  setup_dev_ai_tools
  setup_google_dev_tools
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "$DESKTOP_KIND" != other ]]; then setup_lm_studio; fi
fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if [[ "$PROFILE" == full && "$DESKTOP_KIND" == kde ]] && (( VISUAL_ALLOWED )); then
  setup_full_visual
fi
# Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
if (( WITH_VISUAL_PRESETS && VISUAL_ALLOWED )) && [[ "$DESKTOP_KIND" == kde ]]; then
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Baixar e registrar os presets KDE, incluindo Windows 11? O Layan executa o instalador do projeto terceiro como usuario normal." ||
    die "Instalacao de presets cancelada."
  bash "$PROJECT_ROOT/scripts/catalogo-visual-kde.sh" instalar-todos ||
    die "Falha ao registrar um ou mais presets visuais; consulte o log."
fi
# Desativa o início persistente de opcionais gerenciados, mantendo processos em execução.
apply_lean_startup || warn "Inicializacao manual parcial; consulte o log e execute --lean-startup para revisar."
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if [[ "$PROFILE" == dev || "$PROFILE" == full ]]; then
  record_install_step dev
fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if [[ "$PROFILE" == premium || "$PROFILE" == full ]]; then
  record_install_step premium
fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if [[ "$PROFILE" == full ]]; then
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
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
# Desarma a trap somente depois de finalizar e gravar o inventário.
trap - EXIT
info "Etapas finalizadas. Consulte: bash install.sh --status"
if (( CINNAMON_BACKEND )); then
  info "Perfis: bash scripts/perfis-cinnamon.sh listar"
# Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
elif [[ "$DESKTOP_KIND" == kde ]]; then
  info "Para alternar a barra: bash scripts/perfis-kde.sh listar"
fi
info "Faca logout/login se a sessao ainda nao refletir as novas configuracoes."

