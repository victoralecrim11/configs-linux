#!/usr/bin/env bash
# Catalogo fechado: nenhum nome do usuario vira comando, URL ou pacote arbitrario.
# Colunas: nome|metodo|alvo/descricao. O mesmo catalogo alimenta ajuda, plano e despacho.
only_catalog() {
  cat <<'CAT'
chrome|flatpak|com.google.Chrome
edge|flatpak|com.microsoft.Edge
firefox|flatpak|org.mozilla.firefox
vscode-flatpak|flatpak|com.visualstudio.code
obsidian|flatpak|md.obsidian.Obsidian
dbeaver|flatpak|io.dbeaver.DBeaverCommunity
onlyoffice|flatpak|org.onlyoffice.desktopeditors
eclipse|flatpak|org.eclipse.Java
whatsie|flatpak|com.ktechpit.whatsie
cpu-x|flatpak|io.github.thetumultuousunicornofdarkness.cpu-x
bottles|flatpak|com.usebottles.bottles
lutris|flatpak|net.lutris.Lutris
heroic|flatpak|com.heroicgameslauncher.hgl
git|native|git
gh|native|gh
python|native|python3
pip|native|python3-pip
pipx|native|pipx
java|native|openjdk-21-jdk
maven|native|maven
composer|native|composer
node|native|nodejs npm
plocate|native|plocate
ripgrep|native|ripgrep
inxi|native|inxi
lshw|native|lshw
smartmontools|native|smartmontools
nvme-cli|native|nvme-cli
lm-sensors|native|lm-sensors
htop|native|htop
btop|native|btop
smem|native|smem
powertop|native|powertop
fio|native|fio
wine|native|wine
winetricks|native|winetricks
gsmartcontrol|native|gsmartcontrol
gnome-disk-utility|native|gnome-disk-utility
copyq|native|copyq
touchegg|native|touchegg
xdotool|native|xdotool
gnome-system-monitor|native|gnome-system-monitor
dconf-cli|native|dconf-cli
fira-code|native|fonts-firacode
jetbrains-mono|native|fonts-jetbrains-mono
inter|native|fonts-inter
fonts|native|fonts-firacode fonts-jetbrains-mono fonts-inter
curl|native|curl
wget|native|wget
jq|native|jq
unzip|native|unzip
flatpak|module|Motor Flatpak + remoto Flathub, sem loja grafica
zsh|module|Zsh nativo e PATH de desenvolvimento no zshrc (com backup)
nvm|module|NVM e Node LTS no HOME, sem editar arquivos do shell
mise|module|Mise no HOME, sem runtimes globais
nix|module|Nix multiusuario: /nix, daemon e configuracao do fornecedor
dotnet|module|SDK e runtimes .NET 10 nativos
dotnet10|module|SDK .NET 10 no HOME
dotnet11|module|SDK .NET 11 no HOME
php|module|PHP, Composer e extensoes Laravel
vscode|module|VS Code nativo
rider|module|JetBrains Rider no HOME
theia|module|Eclipse Theia AppImage, JDK 21 e Maven
docker|module|Docker Engine, Compose e Buildx
docker-desktop|module|Docker Desktop, dependencias do fornecedor e KVM
virtualbox|module|VirtualBox e driver do kernel
warp|module|Cloudflare WARP
downloader-studio|module|Video Downloader Studio, repositorio assinado
claude-code|module|Claude Code CLI
claude-desktop|module|Claude Desktop
chatgpt-desktop|module|ChatGPT Desktop
codex|module|Codex CLI, Node/NVM se necessario
openclaude|module|OpenClaude CLI, Node/NVM se necessario
opencode|module|OpenCode CLI, Node/NVM se necessario
gemini|module|Gemini CLI, Node/NVM se necessario
desktop-commander|module|Desktop Commander, Node/NVM e Python
agy|module|Antigravity CLI
antigravity|module|Antigravity IDE no HOME
google-sdks|module|Google SDKs em venvs Python
lm-studio|module|LM Studio AppImage
system-tools|module|Grupo de ferramentas de diagnostico e hardware
windows-apps|module|Grupo Wine, Winetricks e Bottles
windows-games|module|Grupo Lutris e Heroic
native-stack|module|Grupo PHP, .NET nativo, compiladores, Java e Python
ai|module|Grupo CLIs, SDKs, IDEs e apps de IA
CAT
}

only_canonical() {
  case "$1" in
    github-cli) echo gh ;;
    python3) echo python ;;
    nodejs) echo node ;;
    dotnet-home) echo dotnet10 ;;
    dotnet-native) echo dotnet ;;
    codex-cli) echo codex ;;
    gemini-cli) echo gemini ;;
    antigravity-ide) echo antigravity ;;
    google-chrome) echo chrome ;;
    microsoft-edge) echo edge ;;
    tools) echo system-tools ;;
    *) printf '%s\n' "$1" ;;
  esac
}

only_lookup() {
  local name kind target
  while IFS='|' read -r name kind target; do
    if [[ "$name" == "$1" ]]; then printf '%s|%s\n' "$kind" "$target"; return 0; fi
  done < <(only_catalog)
  return 1
}

only_list() {
  local name kind target
  while IFS='|' read -r name kind target; do
    printf '%-24s %s: %s\n' "--$name-only" "$kind" "$target"
  done < <(only_catalog)
}

only_plan() {
  local spec
  spec="$(only_lookup "$1")" || die "Ferramenta desconhecida: $1. Use --list-tools."
  info "Modo isolado: $1 (${spec%%|*}: ${spec#*|})."
  info "Sem perfil, ajustes do desktop, politica global de startup ou registro Dev. Dependencias obrigatorias podem ser instaladas."
  info "Pacman pode exigir upgrade completo; instaladores nativos podem configurar servicos e repositorios."
  case "$1" in
    docker) docker_plan ;;
    virtualbox) virtualbox_plan ;;
    warp) warp_plan ;;
    downloader-studio) studio_plan; studio_backend >/dev/null || die "Studio indisponivel para esta plataforma." ;;
    system-tools) system_tools_plan system-tools-flatpak ;;
    windows-apps|windows-games) windows_compat_plan "$1" ;;
  esac
}

# Instala apenas pacotes do catalogo / dependencias fixas e verifica todos.
# Pacotes indisponiveis nao devem gerar sucesso silencioso.
only_native() {
  local pkg
  local -a missing=()
  for pkg in "$@"; do has_package "$pkg" || missing+=("$pkg"); done
  if (( ${#missing[@]} )); then
    require_cmd sudo
    package_install_safe "Ferramenta isolada" "${missing[@]}" || return 1
  fi
  for pkg in "$@"; do has_package "$pkg" || { warn "Pacote ausente: $pkg"; return 1; }; done
}

only_curl() {
  command -v curl >/dev/null && has_package ca-certificates || only_native curl ca-certificates
}

only_nvm() {
  only_curl || return 1
  setup_nvm --no-shell-config
}

only_compilers() {
  case "$(package_family)" in
    dnf|zypper) only_native gcc gcc-c++ make ;;
    *) only_native build-essential ;;
  esac
}

# Nenhuma chamada a setup_developer, setup_common_desktop, prepare_state ou
# apply_lean_startup. Os instaladores existentes preservam suas proprias verificacoes.
only_run() {
  local name="$1" spec kind target child
  local -a packages
  spec="$(only_lookup "$name")" || return 1
  IFS='|' read -r kind target <<< "$spec"
  case "$kind" in
    flatpak) flatpak_install_app "$target"; return $? ;;
    native) read -ra packages <<< "$target"; only_native "${packages[@]}"; return $? ;;
  esac
  case "$name" in
    flatpak) flatpak_ensure_flathub ;;
    zsh) only_native zsh && setup_zsh_config && zsh_configured ;;
    nvm) only_nvm ;;
    mise) if mise_installed; then return 0; fi; only_curl && setup_mise && mise_installed ;;
    nix) if nix_installed; then return 0; fi; only_curl && setup_nix && nix_installed ;;
    dotnet) setup_dotnet10 && dotnet10_available ;;
    dotnet10|dotnet11) local major="${name#dotnet}"; if dotnet_user_installed "$major"; then return 0; fi; only_curl && setup_dotnet_user "$major" && dotnet_user_installed "$major" ;;
    php) setup_php_dev && [[ -z "$(php_dev_missing)" ]] ;;
    vscode) if vscode_installed; then return 0; fi; setup_vscode && vscode_installed ;;
    rider) if rider_installed; then return 0; fi; only_curl && only_native jq && setup_rider && rider_installed ;;
    theia) only_native openjdk-21-jdk maven python3 && only_curl && setup_theia && theia_installed ;;
    docker) setup_docker_engine && docker_engine_installed && docker_compose_installed && docker_buildx_installed ;;
    docker-desktop) setup_docker_desktop && docker_desktop_installed ;;
    virtualbox) setup_virtualbox && virtualbox_installed && virtualbox_driver_available ;;
    warp) setup_warp && warp_installed ;;
    downloader-studio) setup_downloader_studio && studio_installed ;;
    claude-code) if dev_ai_command_exists claude; then return 0; fi; only_curl && setup_claude_code && dev_ai_command_exists claude ;;
    claude-desktop) if claude_desktop_installed; then return 0; fi; setup_claude_desktop && claude_desktop_installed ;;
    chatgpt-desktop) if dev_ai_command_exists chatgpt; then return 0; fi; only_curl && setup_chatgpt_desktop && dev_ai_command_exists chatgpt ;;
    codex|openclaude|opencode|gemini)
      if dev_ai_command_exists "$name" && { [[ "$name" != openclaude ]] || ! openclaude_legacy_npm; }; then return 0; fi
      only_nvm || return 1
      if [[ "$name" == openclaude ]]; then only_native jq || return 1; fi
      setup_npm_ai_tools "$name" && dev_ai_command_exists "$name" ;;
    desktop-commander) if desktop_commander_installed; then return 0; fi; only_native python3 && only_nvm && setup_desktop_commander && desktop_commander_installed ;;
    agy) if dev_ai_command_exists agy; then return 0; fi; only_curl && setup_google_agy && dev_ai_command_exists agy ;;
    antigravity) if google_ide_installed; then return 0; fi; only_curl && setup_google_ide && google_ide_installed ;;
    google-sdks) if google_sdk_installed; then return 0; fi; only_native python3 python3-venv python3-pip && setup_google_sdks && google_sdk_installed ;;
    lm-studio) if lm_studio_installed; then return 0; fi; only_curl && only_native python3 && setup_lm_studio && lm_studio_installed ;;
    system-tools)
      setup_system_tools system-tools-flatpak || return 1
      while IFS= read -r child; do has_package "$child" || return 1; done < <(system_tools_packages system-tools-flatpak)
      if [[ "${DESKTOP_KIND:-other}" != other ]]; then flatpak_app_installed io.github.thetumultuousunicornofdarkness.cpu-x || return 1; fi ;;
    windows-apps|windows-games)
      windows_compat_supported || { warn "Grupo requer desktop x86_64."; return 1; }
      flatpak_ensure_flathub && setup_windows_compat "$name" ;;
    native-stack)
      only_compilers && only_native openjdk-21-jdk maven pipx python3 python3-pip python3-venv && only_run php && only_run dotnet ;;
    ai)
      for child in claude-code codex openclaude opencode gemini desktop-commander agy google-sdks; do only_run "$child" || return 1; done
      if [[ "${DESKTOP_KIND:-other}" != other ]]; then
        for child in claude-desktop chatgpt-desktop obsidian eclipse antigravity lm-studio; do only_run "$child" || return 1; done
      fi ;;
    *) return 2 ;;
  esac
}
