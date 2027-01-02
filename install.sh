#!/usr/bin/env bash
# Orquestra o perfil de instalação: interpreta opções, identifica a distro e a sessão, simula,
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
# Configuracao de PATH gerenciada para Zsh.
source "$PROJECT_ROOT/lib/zsh.sh"
# shellcheck source=lib/core.sh
source "$PROJECT_ROOT/lib/core.sh"
# shellcheck source=lib/pacman.sh
source "$PROJECT_ROOT/lib/pacman.sh"
# shellcheck source=lib/php-dev.sh
source "$PROJECT_ROOT/lib/php-dev.sh"
# shellcheck source=lib/install-status.sh
source "$PROJECT_ROOT/lib/install-status.sh"
# shellcheck source=lib/docker.sh
source "$PROJECT_ROOT/lib/docker.sh"
# Módulo de VPN Cloudflare, somente sob solicitação.
source "$PROJECT_ROOT/lib/warp.sh"
# Video Downloader Studio: pacote nativo do projeto, opt-in.
source "$PROJECT_ROOT/lib/downloader-studio.sh"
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
# Catalogo de instalacoes isoladas.
source "$PROJECT_ROOT/lib/only-tools.sh"

# Simulação: se 1, não faz instalações ou escritas.
DRY_RUN=0
# Consentimento explícito para ações que aceitam --yes.
YES=0
# Mantém perguntas do perfil quando solicitado.
INTERACTIVE=0
# Autoriza as etapas documentadas do perfil selecionado; não controla diálogos externos.
PROFILE_AUTOMATIC=0
# Perfil explícito; vazio nos modos de manutenção e consulta.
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
WITH_DOWNLOADER_STUDIO=0
# Modo isolado: instala somente o Studio, sem aplicar perfil.
DOWNLOADER_STUDIO_ONLY=0
# Fila na ordem da linha de comando (modos legados tambem podem entrar no lote).
ONLY_TOOLS=()
ONLY_LIST=0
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
# Cliente de banco de dados DBeaver Community via Flathub, sem servidor local.
WITH_DBEAVER=0
# Suite de escritorio ONLYOFFICE Desktop Editors via Flathub.
WITH_ONLYOFFICE=0
# IDE Eclipse Theia e toolchain Java opcionais.
WITH_THEIA=0
# Solicita Google Chrome.
WITH_CHROME=0
# Solicita Microsoft Edge.
WITH_EDGE=0
# Firefox em Flatpak, opcional, sem substituir a copia nativa.
WITH_FIREFOX=0
# Alternativa comunitaria VS Code via Flathub.
WITH_VSCODE_FLATPAK=0
# Instala somente os navegadores solicitados.
BROWSERS_ONLY=0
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
Uso: bash install.sh [--profile dev-fullstack] [opcoes]
  --profile dev-fullstack  Zsh, NVM, Mise, SDK .NET 10 no HOME, Git e Python 3 (alias: dev)
  --dry-run           Mostrar plano SEM modificar arquivos ou usar sudo
  --detect            Detectar a distro sem instalar
  --check-session     Diagnosticar acesso a KDE Wayland e sudo sem instalar
  --status            Consultar o registro Dev Fullstack e pacotes atuais
  --list-profiles     Alias de --status (nao lista perfis visuais KDE)
  --verify-profile N  Conferir pacotes de dev-fullstack (alias: dev)
  --yes               Confirmar etapas (ja e o padrao na instalacao por perfil)
  --interactive       Voltar a perguntar antes de cada etapa do perfil
  --with-node         Opcional: incluir tambem Node.js e npm da distro
  --with-docker       Docker Engine + Compose + Buildx (opcional)
  --with-nix          Nix oficial multiusuario (opt-in: /nix e daemon)
  --with-native-stack  Compiladores/Java/Maven/Python pip no Dev Fullstack; PHP e .NET nativos
  --with-ai           CLIs IA, Desktop Commander, SDKs Google e apps Dev/IA
  --with-virtualbox   VirtualBox e drivers (opcional)
  --with-system-tools  Busca, hardware, diagnostico e Wine
  --with-windows-apps  Wine, Winetricks e Bottles (desktop x86_64)
  --with-windows-games  Lutris e Heroic via Flatpak (desktop x86_64)
  --with-whatsie      Whatsie via Flatpak
  --with-downloader-studio  Video Downloader Studio (desktop x86_64, repositorio assinado)
  --downloader-studio-only  Instalar somente o Studio e dependencias obrigatorias, sem aplicar perfil
  --install-only NOME  Instalar ferramenta do catalogo; pode repetir, sem aplicar perfil
  --NOME-only        Atalho equivalente; combine varios (ex.: --obsidian-only --rider-only)
                     Lote em ordem, sem repetir nomes; pare na primeira falha
  --zsh-only         Instalar Zsh e configurar PATH no zshrc, sem aplicar perfil
  --list-tools       Listar ferramentas e grupos disponiveis no modo isolado
  --with-warp         Cloudflare WARP oficial (opt-in)
  --warp-only         Instalar apenas WARP, sem aplicar perfil
  --with-all-tools    Conjunto amplo anterior + Rider/Theia, DBeaver, ONLYOFFICE, Studio e compatibilidade Windows em desktop (jogos, WARP e Nix opt-in)
  --with-docker-desktop  Incluir Docker Desktop (opcional, exige KVM/x86_64)
  --docker-only       Instalar Docker; combine com --with-docker-desktop ou --docker-desktop-only
  --virtualbox-only   Instalar somente VirtualBox
  --tools-only        Instalar somente ferramentas de busca/hardware/diagnostico
  --xfce-taskbar icons|labels|restore|status  Configurar rotulos da barra de tarefas XFCE
  --xfce-magic-lamp on|off|status  Magic Lamp opcional no Mint XFCE X11 (Compiz)
  --restore-desktop   Restaurar backup visual do desktop ativo (nao desinstala pacotes)
  --fix-window-buttons  Corrigir botoes de janela Cinnamon/GTK sem reinstalar
  --lean-startup      Aplicar inicio manual de apps/servicos opcionais (sem reinstalar)
  --diagnose-ram      Relatorio somente leitura de RAM, boot e autostart
  --optimize-ram      Revisar RAM e desabilitar grupo opcional no boot, com confirmacao
  --with-dotnet11     SDK .NET 11 STS no HOME (adicional)
  --with-dotnet       Usar .NET 10 nativo em vez do SDK no HOME
  --with-vscode       Incluir VS Code nativo
  --with-vscode-flatpak  VS Code via Flathub comunitario (sandbox; alternativa ao nativo)
  --with-rider        Incluir JetBrains Rider no HOME
  --with-dbeaver      DBeaver Community via Flathub (cliente SQL; sem servidor)
  --dbeaver-only      Instalar apenas DBeaver, sem aplicar perfil
  --with-onlyoffice   ONLYOFFICE Desktop Editors via Flathub
  --onlyoffice-only   Instalar apenas ONLYOFFICE, sem aplicar perfil
  --with-theia        Incluir Eclipse Theia (x86_64), JDK 21 e Maven
  --with-chrome       Google Chrome via Flatpak (opcional)
  --with-edge         Microsoft Edge via Flatpak (opcional)
  --with-firefox      Mozilla Firefox via Flatpak (opcional)
  --browsers-only    Instalar somente os navegadores escolhidos, sem aplicar perfil
  --os-release FILE   Apenas com --dry-run: testar a deteccao com fixture
  -h, --help          Ajuda

Backends: APT, Pacman, DNF e Zypper. Versoes novas usam os repositorios nativos.
Wallpaper Dev Fullstack padrao; temas, icones e docks opcionais sao gerenciados separadamente.
Compatibilidade de pacotes e feeds externos e verificada separadamente.
Os extras dev sao opcionais para evitar adicionar repositorios sem necessidade.
Sem --profile, Dev Fullstack e o padrao; use --dry-run para revisar.
Executar o perfil autoriza suas etapas, inclusive repositorios documentados.
Senha sudo, conflitos Pacman, revisao AUR e dialogos externos de seguranca podem exigir intervencao.
HELP
}

# Valida nomes genericos antes de entrar na fila; somente o parser legado
# pode inserir o marcador especial de navegadores.
only_select() {
  local name
  [[ -n "$1" ]] || die "Falta ferramenta para --install-only."
  name="$(only_canonical "$1")"
  only_lookup "$name" >/dev/null || die "Ferramenta desconhecida: $1. Use --list-tools."
  ONLY_TOOLS+=("$name")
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
    --with-downloader-studio) WITH_DOWNLOADER_STUDIO=1; shift ;;
    --downloader-studio-only) DOWNLOADER_STUDIO_ONLY=1; ONLY_TOOLS+=("downloader-studio"); shift ;;
    --warp-only) WARP_ONLY=1; ONLY_TOOLS+=("warp"); shift ;;
    --with-all-tools) WITH_ALL_TOOLS=1; shift ;;
    --with-docker) WITH_DOCKER=1; shift ;;
    --with-docker-desktop) WITH_DOCKER_DESKTOP=1; shift ;;
    --docker-only) DOCKER_ONLY=1; ONLY_TOOLS+=("docker"); shift ;;
    --virtualbox-only) VIRTUALBOX_ONLY=1; ONLY_TOOLS+=("virtualbox"); shift ;;
    --tools-only) TOOLS_ONLY=1; ONLY_TOOLS+=("system-tools"); shift ;;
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
    --with-dbeaver) WITH_DBEAVER=1; shift ;;
    --with-onlyoffice) WITH_ONLYOFFICE=1; shift ;;
    --with-theia) WITH_THEIA=1; shift ;;
    --with-chrome) WITH_CHROME=1; shift ;;
    --with-edge) WITH_EDGE=1; shift ;;
    --with-firefox) WITH_FIREFOX=1; shift ;;
    --with-vscode-flatpak) WITH_VSCODE_FLATPAK=1; shift ;;
    --browsers-only) BROWSERS_ONLY=1; ONLY_TOOLS+=("--browsers-only"); shift ;;
    --with-visual-presets) die "Presets visuais sao independentes: use scripts/perfis-kde.sh ou scripts/perfis-cinnamon.sh." ;;
    --os-release) (($#>=2)) || die "Falta caminho."; OS_RELEASE_FILE="$2"; shift 2 ;;
    --install-only)
      (($#>=2)) || die "Falta ferramenta para --install-only."
      only_select "$2"; shift 2 ;;
    --list-tools) ONLY_LIST=1; shift ;;
    --*-only)
      name="${1#--}"; only_select "${name%-only}"; shift ;;
    -h|--help) help_text; exit 0 ;;
    *) die "Argumento desconhecido: $1. Execute --help." ;;
  esac
done

# Rejeita nomes aposentados antes de qualquer acao, inclusive consulta.
case "$PROFILE" in ""|dev|dev-fullstack) ;; *) die "Perfil invalido: $PROFILE. Use dev-fullstack." ;; esac
case "$VERIFY_PROFILE" in ""|dev|dev-fullstack) ;; *) die "Perfil invalido em --verify-profile: use dev-fullstack." ;; esac

(( !WITH_VSCODE || !WITH_VSCODE_FLATPAK )) || die "Escolha --with-vscode ou --with-vscode-flatpak, nao ambos."

# Mantem o caminho legado para uma unica flag antiga (mensagens, confirmacoes e
# seletores --with-* documentados). Com duas ou mais selecoes, tudo entra na
# mesma fila do catalogo, inclusive os modos legados.
if (( ${#ONLY_TOOLS[@]} == 1 && !ONLY_LIST &&
      (DOWNLOADER_STUDIO_ONLY || WARP_ONLY || TOOLS_ONLY || DOCKER_ONLY || VIRTUALBOX_ONLY || BROWSERS_ONLY) )); then
  ONLY_TOOLS=()
fi

# Valida TODAS as selecoes e os conflitos antes de qualquer operacao.
# Os unicos --with-* admitidos no lote sao os seletores legados acompanhados
# de sua flag --docker-only ou --browsers-only.
if (( ${#ONLY_TOOLS[@]} || ONLY_LIST )); then
  [[ -z "$PROFILE$VERIFY_PROFILE$RAM_MODE$XFCE_MAGIC_LAMP$XFCE_TASKBAR" ]] &&
    (( !WITH_DOWNLOADER_STUDIO && !WITH_WARP &&
       !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES &&
       !LEAN_STARTUP_ONLY && !FIX_WINDOW_BUTTONS && !RESTORE_DESKTOP &&
       !WITH_NODE && !WITH_DOCKER && !WITH_DOTNET &&
       !WITH_VSCODE && !WITH_VSCODE_FLATPAK &&
       (!WITH_DOCKER_DESKTOP || DOCKER_ONLY) &&
       (!(WITH_CHROME || WITH_EDGE || WITH_FIREFOX) || BROWSERS_ONLY) &&
       !WITH_NIX && !WITH_DOTNET11 && !WITH_NATIVE_STACK && !WITH_AI &&
       !WITH_VIRTUALBOX && !WITH_SYSTEM_TOOLS && !WITH_WHATSIE && !WITH_ALL_TOOLS &&
       !WITH_RIDER && !WITH_THEIA && !WITH_DBEAVER && !WITH_ONLYOFFICE && !WITH_WINDOWS_APPS && !WITH_WINDOWS_GAMES &&
       !INTERACTIVE )) || die "Modo isolado nao aceita perfil, outros extras ou modos."
  if (( ONLY_LIST )); then
    (( ${#ONLY_TOOLS[@]} == 0 )) || die "--list-tools e uma consulta isolada."
    only_list
    exit 0
  fi

  # Expande os seletores legados sem instalar ferramentas implicitamente.
  # Normaliza aliases antes e elimina apenas duplicatas da fila explicita.
  selected_tools=()
  add_unique_tool() {
    local existing
    for existing in "${selected_tools[@]}"; do
      [[ "$existing" != "$1" ]] || return 0
    done
    selected_tools+=("$1")
  }
  for name in "${ONLY_TOOLS[@]}"; do
    case "$name" in
      --browsers-only)
        (( WITH_CHROME || WITH_EDGE || WITH_FIREFOX )) || die "--browsers-only exige --with-chrome, --with-edge ou --with-firefox."
        if (( WITH_CHROME )); then add_unique_tool chrome; fi
        if (( WITH_EDGE )); then add_unique_tool edge; fi
        if (( WITH_FIREFOX )); then add_unique_tool firefox; fi
        ;;
      docker)
        add_unique_tool docker
        if (( WITH_DOCKER_DESKTOP )); then add_unique_tool docker-desktop; fi
        ;;
      *) add_unique_tool "$name" ;;
    esac
  done
  ONLY_TOOLS=("${selected_tools[@]}")

  # O lote tem um unico despachante. Nao deixa flags legadas conduzirem ao
  # perfil, aos caminhos antigos ou incluirem extras duas vezes.
  DOWNLOADER_STUDIO_ONLY=0 WARP_ONLY=0 TOOLS_ONLY=0 DOCKER_ONLY=0 VIRTUALBOX_ONLY=0 BROWSERS_ONLY=0
  WITH_DOCKER_DESKTOP=0 WITH_CHROME=0 WITH_EDGE=0 WITH_FIREFOX=0
fi

# O modo Studio isolado aceita apenas --dry-run, --yes e a fixture de simulacao.
# Rejeita combinacoes antes de qualquer comando de manutencao ou instalacao.
if (( DOWNLOADER_STUDIO_ONLY )); then
  [[ -z "$PROFILE$VERIFY_PROFILE$RAM_MODE$XFCE_MAGIC_LAMP$XFCE_TASKBAR" ]] &&
    (( !WITH_DOWNLOADER_STUDIO && !WARP_ONLY && !WITH_WARP &&
       !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES &&
       !TOOLS_ONLY && !DOCKER_ONLY && !VIRTUALBOX_ONLY && !BROWSERS_ONLY &&
       !LEAN_STARTUP_ONLY && !FIX_WINDOW_BUTTONS && !RESTORE_DESKTOP &&
       !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_DOTNET &&
       !WITH_VSCODE && !WITH_VSCODE_FLATPAK && !WITH_CHROME && !WITH_EDGE && !WITH_FIREFOX &&
       !WITH_NIX && !WITH_DOTNET11 && !WITH_NATIVE_STACK && !WITH_AI &&
       !WITH_VIRTUALBOX && !WITH_SYSTEM_TOOLS && !WITH_WHATSIE && !WITH_ALL_TOOLS &&
       !WITH_RIDER && !WITH_THEIA && !WITH_DBEAVER && !WITH_ONLYOFFICE && !WITH_WINDOWS_APPS && !WITH_WINDOWS_GAMES &&
       !INTERACTIVE )) || die "--downloader-studio-only deve ser usado isoladamente."
fi

if (( WARP_ONLY )); then
  [[ -z "$PROFILE$VERIFY_PROFILE$RAM_MODE$XFCE_MAGIC_LAMP$XFCE_TASKBAR" ]] &&
    (( !WITH_WARP && !WITH_DOWNLOADER_STUDIO && !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !TOOLS_ONLY && !DOCKER_ONLY && !VIRTUALBOX_ONLY && !BROWSERS_ONLY && !LEAN_STARTUP_ONLY && !FIX_WINDOW_BUTTONS && !RESTORE_DESKTOP && !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE && !WITH_VSCODE_FLATPAK && !WITH_CHROME && !WITH_EDGE && !WITH_FIREFOX && !WITH_NIX && !WITH_DOTNET11 && !WITH_NATIVE_STACK && !WITH_AI && !WITH_VIRTUALBOX && !WITH_SYSTEM_TOOLS && !WITH_WHATSIE && !WITH_ALL_TOOLS && !WITH_RIDER && !WITH_THEIA && !WITH_DBEAVER && !WITH_ONLYOFFICE && !WITH_WINDOWS_APPS && !WITH_WINDOWS_GAMES && !INTERACTIVE )) || die "--warp-only deve ser usado isoladamente."
fi

# Docker, VirtualBox, tools e navegadores legados tambem devem ser exclusivos.
# As unicas combinacoes aceitas sao escolha de navegadores ou Docker Desktop.
if (( DOCKER_ONLY || VIRTUALBOX_ONLY || TOOLS_ONLY || BROWSERS_ONLY )); then
  [[ -z "$PROFILE$VERIFY_PROFILE$RAM_MODE$XFCE_MAGIC_LAMP$XFCE_TASKBAR" ]] &&
    (( DOCKER_ONLY + VIRTUALBOX_ONLY + TOOLS_ONLY + BROWSERS_ONLY == 1 &&
       !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !LEAN_STARTUP_ONLY &&
       !FIX_WINDOW_BUTTONS && !RESTORE_DESKTOP && !INTERACTIVE &&
       !WITH_NODE && !WITH_DOCKER && !WITH_VSCODE && !WITH_VSCODE_FLATPAK && !WITH_DOTNET &&
       (!WITH_DOCKER_DESKTOP || DOCKER_ONLY) &&
       (!(WITH_CHROME || WITH_EDGE || WITH_FIREFOX) || BROWSERS_ONLY) )) ||
    die "Modo isolado nao aceita perfil, outros extras ou modos."
fi

# New modular flags only apply to installation profiles, never silently to
# isolated modes or read-only commands.
if (( WITH_VSCODE_FLATPAK || WITH_NIX || WITH_DOTNET11 || WITH_NATIVE_STACK || WITH_AI || WITH_VIRTUALBOX || WITH_SYSTEM_TOOLS || WITH_WHATSIE || WITH_ALL_TOOLS || WITH_RIDER || WITH_THEIA || WITH_DBEAVER || WITH_ONLYOFFICE || WITH_WARP || WITH_DOWNLOADER_STUDIO || WITH_WINDOWS_APPS || WITH_WINDOWS_GAMES )); then
  if (( DETECT_ONLY || CHECK_SESSION || LIST_PROFILES || TOOLS_ONLY || DOCKER_ONLY || VIRTUALBOX_ONLY || BROWSERS_ONLY || LEAN_STARTUP_ONLY || FIX_WINDOW_BUTTONS || RESTORE_DESKTOP )) ||
     [[ -n "$VERIFY_PROFILE$RAM_MODE$XFCE_MAGIC_LAMP$XFCE_TASKBAR" ]]; then
    die "Extras modulares exigem instalacao por perfil."
  fi
fi
# O modo de navegadores nao aceita consultas de estado, e flags de navegadores
# nao devem ser ignoradas silenciosamente por consultas somente leitura.
if (( BROWSERS_ONLY || WITH_CHROME || WITH_EDGE || WITH_FIREFOX )); then
  if (( DETECT_ONLY || CHECK_SESSION || LIST_PROFILES )) || [[ -n "$VERIFY_PROFILE" ]]; then
    die "Selecao de navegadores exige uma instalacao, nao uma consulta."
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
       !WITH_DOTNET && !WITH_VSCODE && !WITH_VSCODE_FLATPAK && !WITH_CHROME && !WITH_EDGE && !WITH_FIREFOX )) ||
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
       !WITH_DOTNET && !WITH_VSCODE && !WITH_VSCODE_FLATPAK && !WITH_CHROME && !WITH_EDGE && !WITH_FIREFOX )) ||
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
       !WITH_DOTNET && !WITH_VSCODE && !WITH_VSCODE_FLATPAK && !WITH_CHROME && !WITH_EDGE && !WITH_FIREFOX )) ||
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
       !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE && !WITH_VSCODE_FLATPAK && !WITH_CHROME && !WITH_EDGE && !WITH_FIREFOX )) ||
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
       !WITH_DOTNET && !WITH_VSCODE && !WITH_VSCODE_FLATPAK && !WITH_CHROME && !WITH_EDGE && !WITH_FIREFOX )) ||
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

# Despacho do catalogo isolado, antes de qualquer caminho de perfil.
if (( ${#ONLY_TOOLS[@]} )); then
  (( PLATFORM_OK )) || die "Gerenciador de pacotes nao reconhecido."
  info "Ferramentas selecionadas (${#ONLY_TOOLS[@]}): ${ONLY_TOOLS[*]}"
  for name in "${ONLY_TOOLS[@]}"; do
    only_plan "$name"
  done
  (( !DRY_RUN )) || exit 0
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  confirm "Instalar somente ${ONLY_TOOLS[*]} e suas dependencias necessarias?" || die "Instalacao cancelada."
  for name in "${ONLY_TOOLS[@]}"; do
    info "Instalando: $name"
    # Subshell por ferramenta: isola variaveis/traps/cwd dos instaladores.
    # Sem if/|| no comando, preservando errexit e o codigo da primeira falha.
    (
      readonly batch_tool="$name"
      trap 'rc=$?; if (( rc )); then warn "Falha em $batch_tool (codigo $rc). Lote interrompido."; fi' EXIT
      only_run "$batch_tool"
    )
    info "Concluido: $name"
  done
  info "Instalacao isolada concluida (${#ONLY_TOOLS[@]} ferramenta(s)/grupo(s))."
  exit 0
fi

# Reutiliza o instalador assinado do Studio antes de qualquer etapa do perfil.
# Nenhum registro Dev, backup visual, autostart ou outro extra e aplicado.
if (( DOWNLOADER_STUDIO_ONLY )); then
  (( PLATFORM_OK )) || die "Gerenciador de pacotes nao reconhecido."
  info "Modo isolado: somente Video Downloader Studio e dependencias necessarias; sem perfil."
  studio_plan
  studio_backend >/dev/null || die "Video Downloader Studio indisponivel para esta plataforma."
  (( !DRY_RUN )) || exit 0
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  # A propria rotina confirma a configuracao do repositorio, verifica a
  # assinatura e solicita sudo quando necessario. Propaga falhas ao chamador.
  if ! studio_installed; then require_cmd sudo; fi
  setup_downloader_studio
  exit $?
fi

# Separa o relatório de RAM da instalação isolada de ferramentas.
if (( TOOLS_ONLY )) || [[ -n "$RAM_MODE" ]]; then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" ]] &&
    (( !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !DOCKER_ONLY && !VIRTUALBOX_ONLY && !BROWSERS_ONLY &&
       !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE && !WITH_VSCODE_FLATPAK &&
       !WITH_CHROME && !WITH_EDGE && !WITH_FIREFOX )) || die "Modo de ferramentas/RAM deve ser usado isoladamente."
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
  system_tools_plan system-tools-flatpak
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
  setup_system_tools system-tools-flatpak || die "Ferramentas de sistema incompletas."
  missing_tools=()
  # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
  while IFS= read -r pkg; do
    has_package "$pkg" || missing_tools+=("$pkg")
  done < <(system_tools_packages system-tools-flatpak)
  while IFS= read -r app_id; do
    flatpak_app_installed "$app_id" || missing_tools+=("$app_id")
  done < <(profile_flatpak_ids system-tools-flatpak)
  # Verifica a expressão numérica antes de entrar nas próximas etapas.
  (( ${#missing_tools[@]} == 0 )) || die "Ferramentas ausentes: ${missing_tools[*]}"
  exit 0
fi

# Valida o modo isolado, imprime o plano e só instala após consentimento.
if (( VIRTUALBOX_ONLY )); then
  [[ -z "$PROFILE" && -z "$VERIFY_PROFILE" ]] &&
    (( !DETECT_ONLY && !CHECK_SESSION && !LIST_PROFILES && !DOCKER_ONLY && !BROWSERS_ONLY &&
       !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_DOTNET && !WITH_VSCODE && !WITH_VSCODE_FLATPAK &&
       !WITH_CHROME && !WITH_EDGE && !WITH_FIREFOX )) || die "--virtualbox-only deve ser usado isoladamente."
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
      warn "A personalizacao Cinnamon exige sessao Cinnamon X11 (nao Wayland). Escolha Cinnamon na tela de login e abra o terminal." ;;
    kde)
      # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
      if kde_wayland_session_ok; then info "Sessao KDE Plasma Wayland acessivel para o instalador."; exit 0; fi ;;
  esac
  warn "A personalizacao grafica nao deve continuar neste shell; Dev Fullstack continua disponivel."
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
  [[ -z "$PROFILE" ]] && (( !BROWSERS_ONLY && !WITH_NODE && !WITH_VSCODE && !WITH_VSCODE_FLATPAK && !WITH_DOTNET && !WITH_CHROME && !WITH_EDGE && !WITH_FIREFOX )) || die "--docker-only nao aceita perfil nem outros extras."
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
  exit $?
fi

# Instala so os navegadores selecionados, sem alterar preferencias ou startup.
if (( BROWSERS_ONLY )); then
  # Verifica a expressão numérica antes de entrar nas próximas etapas.
  (( WITH_CHROME || WITH_EDGE || WITH_FIREFOX )) || die "--browsers-only exige --with-chrome, --with-edge ou --with-firefox."
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -z "$PROFILE" ]] && (( !WITH_NODE && !WITH_DOCKER && !WITH_DOCKER_DESKTOP && !WITH_VSCODE && !WITH_VSCODE_FLATPAK && !WITH_DOTNET )) || die "--browsers-only nao aceita perfil nem outros extras."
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
  # O helper solicita sudo apenas quando o motor ou escopo sistema exigir.
  setup_requested_browsers
  exit $?
fi

# O perfil unico e o padrao; "dev" e apenas alias para o mesmo registro historico.
PROFILE=dev
# Preserva o backup KDE antes dos ajustes comuns, quando a sessao permite.
BACKUP_KDE_ALLOWED=0
if [[ "$DESKTOP_KIND" == kde ]] && kde_wayland_session_ok &&
   command -v kwriteconfig6 >/dev/null && command -v plasmashell >/dev/null &&
   [[ -s "${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc" ]]; then
  BACKUP_KDE_ALLOWED=1
fi
# Serializa os módulos solicitados para evitar divergência entre plano, instalação e status.
if (( WITH_WINDOWS_APPS || WITH_WINDOWS_GAMES )) && ! windows_compat_supported; then
  die "Compatibilidade Windows: requer desktop reconhecido e arquitetura x86_64."
fi
REQUESTED_EXTRAS="$(install_status_requested_extras)"
DISPLAY_EXTRAS="$REQUESTED_EXTRAS"
# Zsh faz parte da base nova; registros antigos nao passam a exigi-lo.
if [[ "$REQUESTED_EXTRAS" == none ]]; then REQUESTED_EXTRAS=zsh; else REQUESTED_EXTRAS+=,zsh; fi
# Executar a instalacao autoriza apenas as etapas Dev Fullstack
# e os extras selecionados. Modos isolados ja retornaram acima e ficam inalterados.
if (( ! INTERACTIVE )); then
  YES=1
  PROFILE_AUTOMATIC=1
fi
info "Perfil: dev-fullstack"
if (( PROFILE_AUTOMATIC )); then
  info "Confirmacoes do perfil: automaticas (use --interactive para revisar cada etapa)."
  info "Inclui repositorios de terceiros documentados e extras selecionados; revise com --dry-run."
else
  info "Confirmacoes do perfil: interativas."
fi
# Se a simulação estiver ativa, mantém a operação sem escrita; não avance para a instalação real.
if (( DRY_RUN )); then
  info "SIMULACAO: nenhuma alteracao sera aplicada."
  if [[ "$DESKTOP_KIND" == kde || "$DESKTOP_KIND" == cinnamon || "$DESKTOP_KIND" == xfce ]]; then
    bash "$PROJECT_ROOT/scripts/wallpaper-dev.sh" --dry-run
  fi
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "$DESKTOP_KIND" == kde || "$DESKTOP_KIND" == cinnamon ]]; then info "Tema escuro padrao em todos os perfis graficos suportados."; fi
  info "Inicializacao manual: aplicativos opcionais, Docker/containerd, Nix e servicos dev conhecidos; dock gerenciada Cinnamon, CopyQ, Touchegg e servicos essenciais preservados."
  info "Dev Fullstack: Git, Python 3, NVM/Node.js LTS e Mise no HOME (sem runtimes Mise globais). Zsh nativo com PATH de desenvolvimento, backup e sem troca de shell de login."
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
  if profile_has "$REQUESTED_EXTRAS" vscode; then info "VS Code nativo (opcional)."; fi
  if profile_has "$REQUESTED_EXTRAS" vscode-flatpak; then info "VS Code via Flathub comunitario (com.visualstudio.code); SDKs, terminal e extensoes no sandbox."; fi
  if profile_has "$REQUESTED_EXTRAS" dbeaver; then info "DBeaver Community (io.dbeaver.DBeaverCommunity, Flathub comunitario); cliente SQL sem instalar servidor de banco."; fi
  if profile_has "$REQUESTED_EXTRAS" onlyoffice; then info "ONLYOFFICE Desktop Editors (org.onlyoffice.desktopeditors, Flathub); documentos, planilhas, apresentacoes e PDFs."; fi
  if profile_has "$REQUESTED_EXTRAS" rider; then info "JetBrains Rider: tarball oficial no HOME, SHA-256, sem autostart."; fi
  if profile_has "$REQUESTED_EXTRAS" theia; then info "Eclipse Theia: AppImage oficial x86_64 no HOME, SHA-512, JDK 21 e Maven, sem autostart."; fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$REQUESTED_EXTRAS" docker; then docker_plan; fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$REQUESTED_EXTRAS" virtualbox; then virtualbox_plan; fi
  browser_plan
  info "Catalogo Developer: $(developer_packages "$REQUESTED_EXTRAS" | while IFS= read -r pkg; do package_resolve "$pkg"; done | paste -sd ' ' -)"
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$REQUESTED_EXTRAS" warp; then warp_plan; fi
  if profile_has "$REQUESTED_EXTRAS" downloader-studio; then studio_plan; fi
  if profile_has "$REQUESTED_EXTRAS" system-tools; then system_tools_plan "$REQUESTED_EXTRAS"; fi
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
  info "Modulos solicitados: $DISPLAY_EXTRAS. Nenhum pacote existente sera removido."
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
# Solicita autorização no modo apropriado antes de prosseguir com a alteração.
confirm "Instalar o perfil dev-fullstack no sistema $DISTRO_NAME e configurar inicio manual dos opcionais? Containers e Nix podem exigir inicio manual apos o boot." ||
  die "Instalacao cancelada pelo usuario."
# Solicita/renova a autenticação sudo antes das ações administrativas necessárias.
sudo -v || die "Nao foi possivel obter permissao administrativa."

# Restringe as permissões padrão de arquivos de estado criados pelo processo.
umask 077
# A partir daqui há instalação real: grava logs e prepara backups por usuário.
prepare_state
# Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
if [[ "$DESKTOP_KIND" == kde ]] && (( BACKUP_KDE_ALLOWED )); then backup_kde; fi

# Registra apenas Dev Fullstack e preserva o arquivo dev.state de instalações anteriores.
# Nenhum registro legado de Premium/Full e apagado ou regravado.
install_failure_record() {
  local code="$1"
  if (( code != 0 )); then
    install_status_write dev falhou "$REQUESTED_EXTRAS" instalador \
      "Etapa interrompida; consulte o log $LOG_FILE" ||
      warn "Nao foi possivel registrar a falha do Dev Fullstack."
  fi
}
trap 'install_failure_record "$?"' EXIT

setup_developer "$REQUESTED_EXTRAS"
# Prepara Flathub antes dos aplicativos graficos.
setup_common_desktop "$REQUESTED_EXTRAS"
# Ajuste visual do perfil completo; os modos isolados ja encerraram a execucao.
if [[ "$DESKTOP_KIND" == cinnamon || "$DESKTOP_KIND" == kde || "$DESKTOP_KIND" == xfce ]]; then
  bash "$PROJECT_ROOT/scripts/wallpaper-dev.sh" --apply || warn "Wallpaper nao aplicado; execute scripts/wallpaper-dev.sh na sessao grafica."
fi
(setup_requested_browsers) || warn "Navegadores opcionais incompletos; consulte --verify-profile."
if profile_has "$REQUESTED_EXTRAS" vscode-flatpak; then flatpak_install_app com.visualstudio.code || warn "VS Code Flatpak incompleto; consulte --verify-profile."; fi
# Mesmo ID e helper do modo isolado; falha sera auditada no inventario Flatpak.
if profile_has "$REQUESTED_EXTRAS" dbeaver; then flatpak_install_app io.dbeaver.DBeaverCommunity || warn "DBeaver Community incompleto; consulte --verify-profile."; fi
if profile_has "$REQUESTED_EXTRAS" onlyoffice; then flatpak_install_app org.onlyoffice.desktopeditors || warn "ONLYOFFICE incompleto; consulte --verify-profile."; fi
if profile_has "$REQUESTED_EXTRAS" downloader-studio; then setup_downloader_studio || warn "Video Downloader Studio incompleto; consulte --verify-profile."; fi
if profile_has "$REQUESTED_EXTRAS" warp; then setup_warp || warn "Cloudflare WARP incompleto; consulte --verify-profile."; fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if profile_has "$REQUESTED_EXTRAS" system-tools; then setup_system_tools "$REQUESTED_EXTRAS" || warn "Ferramentas de sistema incompletas; consulte --verify-profile."; fi
# Flatpak/Flathub já foi preparado pelo módulo comum. Falhas são auditadas no inventário.
if profile_has "$REQUESTED_EXTRAS" windows-apps || profile_has "$REQUESTED_EXTRAS" windows-games; then
  setup_windows_compat "$REQUESTED_EXTRAS" || warn "Compatibilidade Windows incompleta; confira --verify-profile e o log."
fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if profile_has "$REQUESTED_EXTRAS" dotnet; then setup_dotnet10; fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if profile_has "$REQUESTED_EXTRAS" native-stack; then setup_php_dev; fi
# Restringe a etapa ao perfil ou módulo explicitamente selecionado.
if profile_has "$REQUESTED_EXTRAS" ai; then
  setup_dev_ai_tools
  setup_google_dev_tools
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "$DESKTOP_KIND" != other ]]; then setup_lm_studio; fi
fi
# Desativa o início persistente de opcionais gerenciados, mantendo processos em execução.
apply_lean_startup || warn "Inicializacao manual parcial; consulte o log e execute --lean-startup para revisar."
# Confere os componentes efetivamente presentes antes de registrar o resultado.
if install_status_check dev "$REQUESTED_EXTRAS"; then
  status=concluido
  info "Verificacao dev-fullstack: $INSTALL_STATUS_PRESENT/$INSTALL_STATUS_TOTAL pacotes presentes."
else
  status=parcial
  warn "Verificacao dev-fullstack: ausentes $INSTALL_STATUS_MISSING."
fi
install_status_write dev "$status" "$REQUESTED_EXTRAS" instalador "$INSTALL_STATUS_MISSING" ||
  die "Nao foi possivel registrar o status de dev-fullstack."
info "Status registrado: dev-fullstack=$status."
# Desarma a trap somente depois de finalizar e gravar o inventário.
trap - EXIT
info "Etapas finalizadas. Consulte: bash install.sh --status"
if [[ "$DESKTOP_KIND" == cinnamon ]]; then
  info "Temas independentes: bash scripts/perfis-cinnamon.sh listar"
# Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
elif [[ "$DESKTOP_KIND" == kde ]]; then
  info "Para alternar a barra: bash scripts/perfis-kde.sh listar"
fi
info "Faca logout/login se a sessao ainda nao refletir as novas configuracoes."

