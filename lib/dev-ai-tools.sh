#!/usr/bin/env bash
# Ferramentas de IA e notas para Dev Fullstack e Full.
dev_ai_command_exists() (
  local executable="$1"
  export PATH="$HOME/.local/bin:$PATH"
  command -v "$executable" >/dev/null 2>&1 && return 0
  set +u
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  [[ -s "$NVM_DIR/nvm.sh" ]] || return 1
  source "$NVM_DIR/nvm.sh" --no-use
  nvm use default >/dev/null 2>&1 || return 1
  command -v "$executable" >/dev/null 2>&1
)

obsidian_installed() {
  command -v flatpak >/dev/null 2>&1 &&
    { flatpak info --user md.obsidian.Obsidian >/dev/null 2>&1 ||
      flatpak info --system md.obsidian.Obsidian >/dev/null 2>&1; }
}

setup_obsidian() {
  if obsidian_installed; then info "Obsidian Flatpak ja instalado."; return 0; fi
  if flatpak_flathub_exists --user; then
    flatpak install --user -y flathub md.obsidian.Obsidian ||
      die "Falha ao instalar Obsidian."
  elif flatpak_flathub_exists --system; then
    sudo flatpak install --system -y flathub md.obsidian.Obsidian ||
      die "Falha ao instalar Obsidian."
  else
    die "Flathub indisponivel para instalar Obsidian."
  fi
  obsidian_installed || die "Obsidian nao encontrado apos instalacao."
}

# Preserve existing user menu overrides and use the exported exact Flatpak entry.
setup_obsidian_development_menu() {
  local data="${XDG_DATA_HOME:-$HOME/.local/share}" entry target
  target="$data/applications/md.obsidian.Obsidian.desktop"
  [[ ! -e "$target" && ! -L "$target" ]] || return 0
  for entry in "$data/flatpak/exports/share/applications/md.obsidian.Obsidian.desktop" /var/lib/flatpak/exports/share/applications/md.obsidian.Obsidian.desktop; do
    [[ -r "$entry" ]] || continue
    mkdir -p "$data/applications"
    (set -o noclobber; sed '/^Categories=/ { /Development;/! s/$/Development;/; }' "$entry" > "$target") || return 1
    chmod 0644 "$target"
    return 0
  done
}
eclipse_installed() {
  command -v eclipse >/dev/null 2>&1 || {
    command -v flatpak >/dev/null && { flatpak info --user org.eclipse.Java >/dev/null 2>&1 || flatpak info --system org.eclipse.Java >/dev/null 2>&1; }
  }
}
setup_eclipse() {
  eclipse_installed && return 0
  confirm "Instalar Eclipse IDE for Java Developers via Flathub (Flatpak comunitario)?" || return 0
  if flatpak_flathub_exists --user; then
    flatpak install --user -y flathub org.eclipse.Java
  elif flatpak_flathub_exists --system; then
    sudo flatpak install --system -y flathub org.eclipse.Java
  else
    warn "Flathub indisponivel para Eclipse."
  fi
}

setup_claude_code() {
  if dev_ai_command_exists claude; then info "Claude Code ja disponivel."; return 0; fi
  local installer
  installer="$(mktemp)"
  curl --fail --show-error --location --retry 2 https://claude.ai/install.sh -o "$installer" ||
    { rm -f -- "$installer"; die "Falha ao baixar Claude Code."; }
  bash "$installer" || { rm -f -- "$installer"; die "Falha no instalador Claude Code."; }
  rm -f -- "$installer"
  dev_ai_command_exists claude || die "Claude Code nao encontrado apos instalacao."
  info "Claude Code instalado no usuario. Se necessario, inclua ~/.local/bin no PATH."
}

setup_npm_ai_tools() (
  set +u
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  [[ -s "$NVM_DIR/nvm.sh" ]] || die "NVM necessario para Codex e OpenClaude."
  source "$NVM_DIR/nvm.sh" --no-use
  nvm use default >/dev/null || die "Node padrao indisponivel."
  local executable package prefix failed=0
  prefix="$(npm prefix -g)" || die "Prefixo npm global indisponivel."
  while read -r executable package; do
    if [[ -x "$prefix/bin/$executable" ]]; then
      info "$executable ja disponivel; instalacao preservada."
      continue
    fi
    if ! npm install -g "$package" || [[ ! -x "$prefix/bin/$executable" ]]; then
      warn "Falha ao instalar $package; perfil parcial."
      failed=1
    fi
  done <<'PACKAGES'
codex @openai/codex
openclaude @gitlawb/openclaude
opencode opencode-ai
gemini @google/gemini-cli
PACKAGES
  return "$failed"
)

setup_chatgpt_desktop() {
  if dev_ai_command_exists chatgpt; then info "ChatGPT Desktop ja disponivel."; return 0; fi
  local arch temp pkg simulation actual
  arch="$(uname -m)"
  case "$arch" in
    x86_64) arch=amd64 ;;
    aarch64|arm64) arch=arm64 ;;
    *) die "Arquitetura sem pacote ChatGPT Desktop: $arch" ;;
  esac
  if [[ "$(package_family)" == dnf || "$(package_family)" == zypper ]]; then
    package_install_optional "ChatGPT Desktop (repositorios configurados)" chatgpt
    dev_ai_command_exists chatgpt || warn "ChatGPT Desktop: sem instalador RPM integrado; mantendo Codex CLI."
    return 0
  fi
  if [[ "$(package_family)" == pacman ]]; then
    if [[ "$DISTRO_ID" != cachyos && "$DISTRO_ID" != arch ]]; then
      package_install_optional "ChatGPT Desktop (repositorios configurados)" chatgpt
      dev_ai_command_exists chatgpt || warn "ChatGPT Desktop: derivada Arch sem instalador homologado."
      return 0
    fi
    confirm "Instalar ChatGPT Desktop pelo script oficial OpenAI? Ele configura o repositorio assinado e executa upgrade completo do Pacman." ||
      die "Instalacao ChatGPT Desktop cancelada."
    temp="$(mktemp)"
    curl --proto '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
      https://persistent.oaistatic.com/codex-app-prod/linux/install-arch.sh -o "$temp" ||
      { rm -f -- "$temp"; die "Falha ao baixar instalador ChatGPT."; }
    sudo bash "$temp" || { rm -f -- "$temp"; die "Falha no instalador ChatGPT."; }
    rm -f -- "$temp"
  else
    if [[ "$DISTRO_BACKEND" == lmde || "$DISTRO_BACKEND" == mint ]]; then
      confirm "ChatGPT Desktop nao homologa Mint/LMDE. Tentar pacote Debian/Ubuntu com simulacao APT?" ||
        die "Instalacao ChatGPT Desktop cancelada."
    fi
    temp="$(mktemp -d)"
    pkg="$temp/chatgpt_$arch.deb"
    curl --proto '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
      "https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_$arch.deb" -o "$pkg" ||
      { rm -rf -- "$temp"; die "Falha ao baixar ChatGPT Desktop."; }
    actual="$(dpkg-deb --field "$pkg" Package)" || { rm -rf -- "$temp"; die "Pacote ChatGPT invalido."; }
    [[ "$actual" == chatgpt && "$(dpkg-deb --field "$pkg" Architecture)" == "$arch" ]] ||
      { rm -rf -- "$temp"; die "Pacote ChatGPT com nome ou arquitetura inesperados."; }
    chmod 0755 "$temp"
    simulation="$(LC_ALL=C apt-get --simulate install "$pkg" 2>&1)" ||
      { rm -rf -- "$temp"; die "Simulacao APT ChatGPT falhou: $simulation"; }
    if grep -Eq '^(Remv|Purg) ' <<< "$simulation"; then
      rm -rf -- "$temp"
      die "APT removeria pacotes ao instalar ChatGPT."
    fi
    profile_apt_install install --no-remove -y "$pkg" || { rm -rf -- "$temp"; die "Falha ao instalar ChatGPT Desktop."; }
    rm -rf -- "$temp"
  fi
  dev_ai_command_exists chatgpt || die "ChatGPT Desktop nao encontrado apos instalacao."
}

# Claude Desktop is distinct from Claude Code. Preserve previous installations,
# including known community packaging, instead of replacing them.
claude_desktop_installed() {
  command -v claude-desktop >/dev/null 2>&1 ||
    command -v claude-desktop-unofficial >/dev/null 2>&1 ||
    [[ -x "$HOME/.local/bin/claude-desktop" || -x "$HOME/.local/bin/claude-desktop-unofficial" ]]
}

# Verify exactly the primary Anthropic key documented for its Linux APT feed.
claude_desktop_key_valid() {
  local fingerprint
  fingerprint="$(gpg --batch --no-options --with-colons --show-keys "$1" 2>/dev/null |
    awk -F: '$1=="pub"{primary=1;next} $1=="fpr" && primary{print $10;primary=0}')" || return 1
  [[ "$fingerprint" == 31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE ]]
}

setup_claude_desktop_apt() (
  local arch tmp keyring=/usr/share/keyrings/claude-desktop-archive-keyring.asc
  local source_file=/etc/apt/sources.list.d/claude-desktop.list
  arch="$(dpkg --print-architecture)" || die "Arquitetura APT desconhecida."
  case "$arch" in amd64|arm64) ;; *) die "Claude Desktop oficial indisponivel para $arch." ;; esac
  case "${DISTRO_BACKEND:-}" in
    debian|ubuntu)
      # Minimum supported release; no upper version pin on official stable feed.
      if [[ "$DISTRO_BACKEND" == debian ]]; then
        dpkg --compare-versions "${DISTRO_VERSION:-0}" ge 12 || die "Claude Desktop exige Debian 12+."
      else
        dpkg --compare-versions "${DISTRO_VERSION:-0}" ge 22.04 || die "Claude Desktop exige Ubuntu 22.04+."
      fi ;;
    mint|lmde) ;;
    *) die "Claude Desktop: derivada APT nao identificada como Debian, Ubuntu, Mint ou LMDE." ;;
  esac
  if ! grep -Rqs 'https://downloads.claude.ai/claude-desktop/apt/stable' /etc/apt/sources.list.d /etc/apt/sources.list 2>/dev/null; then
    local message="Adicionar repositorio APT oficial assinado da Anthropic para Claude Desktop beta?"
    if [[ "$DISTRO_BACKEND" == mint || "$DISTRO_BACKEND" == lmde ]]; then
      message+=" Mint/LMDE sao derivados; tentativa de compatibilidade sem homologacao separada."
    fi
    confirm "$message" || die "Repositorio Claude Desktop nao autorizado."
    package_install_safe "Assinatura Claude Desktop" curl ca-certificates gnupg
    tmp="$(mktemp -d)" || die "Nao foi possivel criar diretorio temporario."
    trap 'rm -rf -- "$tmp"' EXIT
    export GNUPGHOME="$tmp/gnupg"
    mkdir -m 700 "$GNUPGHOME" || die "Nao foi possivel criar chaveiro temporario."
    curl --proto '=https' --proto-redir '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
      --connect-timeout 15 --max-time 90 https://downloads.claude.ai/claude-desktop/key.asc -o "$tmp/key.asc" ||
      die "Falha ao baixar chave Claude Desktop."
    claude_desktop_key_valid "$tmp/key.asc" || die "Fingerprint da chave Claude Desktop divergente; nenhuma fonte adicionada."
    [[ ! -e "$source_file" && ! -L "$source_file" ]] || die "Fonte $source_file existente, revise sem sobrescrever."
    if [[ -e "$keyring" || -L "$keyring" ]]; then
      [[ ! -L "$keyring" ]] && claude_desktop_key_valid "$keyring" ||
        die "Chave Claude Desktop existente divergente; nao sobrescrevendo."
    else
      sudo install -m 0644 "$tmp/key.asc" "$keyring" || die "Falha ao instalar chave Claude Desktop."
    fi
    printf 'deb [arch=%s signed-by=%s] https://downloads.claude.ai/claude-desktop/apt/stable stable main\n' "$arch" "$keyring" > "$tmp/claude-desktop.list"
    sudo install -m 0644 "$tmp/claude-desktop.list" "$source_file" || die "Falha ao configurar fonte Claude Desktop."
    APT_UPDATED=0
  fi
  package_install_safe "Claude Desktop beta (APT, sem remocoes)" claude-desktop
  claude_desktop_installed || die "Claude Desktop nao encontrado apos instalacao."
)

setup_claude_desktop() (
  if claude_desktop_installed; then info "Claude Desktop ja disponivel; instalacao preservada."; return 0; fi
  local pkg
  if [[ "$(package_family)" == apt ]]; then
    setup_claude_desktop_apt
    return $?
  fi
  # Reuse already configured native repositories; never install Debian packages
  # on RPM/Pacman distributions or silently add an unofficial repository.
  for pkg in claude-desktop claude-desktop-unofficial; do
    if package_pick "$pkg" >/dev/null; then
      confirm "Instalar $pkg dos repositorios configurados? Fora do APT oficial, o empacotamento e comunitario." ||
        die "Claude Desktop comunitario nao autorizado."
      package_install_safe "Claude Desktop comunitario" "$pkg"
      claude_desktop_installed || die "Claude Desktop nao encontrado apos instalacao."
      return 0
    fi
  done
  if [[ "$(package_family)" == pacman ]] &&
    { [[ "${DISTRO_BACKEND:-}" == cachyos ]] || command -v paru >/dev/null || command -v yay >/dev/null; }; then
    warn "Claude Desktop no Arch/CachyOS: AUR comunitario, nao pacote oficial Anthropic."
    aur_install_confirmed claude-desktop || die "Claude Desktop AUR indisponivel ou cancelado."
    claude_desktop_installed || die "Claude Desktop nao encontrado apos instalacao AUR."
    return 0
  fi
  die "Claude Desktop: sem pacote nativo nos repositorios configurados. Consulte docs/instalacao.md."
)

desktop_commander_node_supported() {
  command -v node >/dev/null &&
    node -e 'const [a,b]=process.versions.node.split(".").map(Number); process.exit(a>22 || a===22 && b>=12 ? 0 : 1)' >/dev/null
}

desktop_commander_installed() (
  [[ -x "$HOME/.local/bin/desktop-commander-local" && -x "$HOME/.local/bin/desktop-commander-remote" ]] || return 1
  set +u
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  if [[ -s "$NVM_DIR/nvm.sh" ]]; then
    source "$NVM_DIR/nvm.sh" --no-use
    nvm use default >/dev/null 2>&1 || return 1
  fi
  local prefix
  prefix="$(npm prefix -g)" && desktop_commander_node_supported && [[ -x "$prefix/bin/desktop-commander" ]]
)

setup_desktop_commander() (
  set +u
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  [[ -s "$NVM_DIR/nvm.sh" ]] || die "Desktop Commander requer NVM/Node.js."
  source "$NVM_DIR/nvm.sh" --no-use
  nvm use default >/dev/null || die "Node padrao indisponivel."
  desktop_commander_node_supported ||
    die "Desktop Commander requer Node.js >=22.12; atualize o Node padrao."
  local prefix
  prefix="$(npm prefix -g)" || die "Prefixo npm global indisponivel."
  if [[ ! -x "$prefix/bin/desktop-commander" ]]; then
    npm install -g @wonderwhy-er/desktop-commander || die "Falha ao instalar Desktop Commander."
  fi
  [[ -x "$prefix/bin/desktop-commander" ]] || die "Executavel global Desktop Commander indisponivel."
  local mode target desktop launcher="${PROJECT_ROOT:?}/scripts/desktop-commander-launcher.sh"
  mkdir -p -- "$HOME/.local/bin" || die "Nao foi possivel criar ~/.local/bin."
  for mode in local remote; do
    target="$HOME/.local/bin/desktop-commander-$mode"
    if [[ -e "$target" || -L "$target" ]]; then
      if [[ -f "$target" && ! -L "$target" && "$(sha256sum "$target" | cut -d" " -f1)" == 6c4e0fa94c89e66e10678a259474b0276132536b2ea4a5c1941a96bd5d211d0f ]]; then
        install -m 0755 "$launcher" "$target" || die "Falha ao atualizar launcher original."
      else
        [[ -x "$target" ]] && cmp -s "$launcher" "$target" || die "Launcher $target preexistente; preservado."
      fi
    else
      install -m 0755 "$launcher" "$target" || die "Falha ao instalar launcher Desktop Commander."
    fi
  done
  if [[ "${DESKTOP_KIND:-other}" != other ]]; then
    desktop="${XDG_DATA_HOME:-$HOME/.local/share}/applications/linux-hybrid-desktop-commander.desktop"
    if [[ ! -e "$desktop" && ! -L "$desktop" ]]; then
      mkdir -p -- "$(dirname "$desktop")" || die "Nao foi possivel criar pasta de aplicativos."
      python3 - "$HOME/.local/bin/desktop-commander-remote" "$desktop" <<'PY_MENU' || die "Falha ao criar atalho Desktop Commander."
import sys
target, desktop = sys.argv[1:]
if "\n" in target or "\r" in target:
    raise SystemExit("Caminho de atalho invalido")
escaped = "".join(("\\" + c) if c in (chr(92), chr(34), chr(36), chr(96)) else c for c in target)
with open(desktop, "x", encoding="utf-8") as f:
    f.write("[Desktop Entry]\nType=Application\nName=Desktop Commander Remote\n")
    f.write('Exec="' + escaped.replace("\\", "\\\\").replace("%", "%%") + '"\n')
    f.write("Terminal=true\nIcon=utilities-terminal\nCategories=Development;Utility;\n")
PY_MENU
    fi
  fi
  desktop_commander_installed || die "Desktop Commander nao encontrado apos instalacao."
  info "Desktop Commander instalado. Para parear, abra Desktop Commander Remote no menu ou execute ~/.local/bin/desktop-commander-remote."
  info "MCP local: ~/.local/bin/desktop-commander-local. Nenhum servidor foi iniciado, pareado ou autorizado automaticamente."
)

setup_dev_ai_tools() {
  if command -v curl >/dev/null; then setup_claude_code; else warn "Claude Code: curl indisponivel."; fi
  if [[ -s "${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}/nvm.sh" || -s "$HOME/.nvm/nvm.sh" ]]; then
    setup_npm_ai_tools || warn "Uma ou mais CLIs npm incompletas; consulte --verify-profile."
  else
    warn "Codex/OpenClaude: NVM indisponivel."
  fi
  setup_desktop_commander || warn "Desktop Commander incompleto; consulte o log e repita o perfil."
  if [[ "${DESKTOP_KIND:-other}" != other ]]; then
    setup_claude_desktop || warn "Claude Desktop incompleto; consulte o log e repita o perfil."
    if command -v flatpak >/dev/null; then setup_obsidian; setup_obsidian_development_menu || warn "Menu Obsidian nao atualizado."; setup_eclipse || warn "Eclipse incompleto."; else warn "Obsidian: Flatpak indisponivel."; fi
    if command -v curl >/dev/null; then setup_chatgpt_desktop; else warn "ChatGPT Desktop: curl indisponivel."; fi
  else
    warn "Sem desktop identificado: Obsidian, Claude Desktop e ChatGPT Desktop nao instalados."
  fi
}
