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
  local executable package
  while read -r executable package; do
    if command -v "$executable" >/dev/null 2>&1; then
      info "$executable ja disponivel; instalacao preservada."
      continue
    fi
    npm install -g "$package" || die "Falha ao instalar $package."
    command -v "$executable" >/dev/null 2>&1 || die "$executable nao encontrado apos instalacao."
  done <<'PACKAGES'
codex @openai/codex
openclaude @gitlawb/openclaude
PACKAGES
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
    sudo apt-get install --no-remove -y "$pkg" || { rm -rf -- "$temp"; die "Falha ao instalar ChatGPT Desktop."; }
    rm -rf -- "$temp"
  fi
  dev_ai_command_exists chatgpt || die "ChatGPT Desktop nao encontrado apos instalacao."
}

setup_dev_ai_tools() {
  if command -v curl >/dev/null; then setup_claude_code; else warn "Claude Code: curl indisponivel."; fi
  if [[ -s "${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}/nvm.sh" || -s "$HOME/.nvm/nvm.sh" ]]; then
    setup_npm_ai_tools
  else
    warn "Codex/OpenClaude: NVM indisponivel."
  fi
  if [[ "${DESKTOP_KIND:-other}" != other ]]; then
    if command -v flatpak >/dev/null; then setup_obsidian; else warn "Obsidian: Flatpak indisponivel."; fi
    if command -v curl >/dev/null; then setup_chatgpt_desktop; else warn "ChatGPT Desktop: curl indisponivel."; fi
  else
    warn "Sem desktop identificado: Obsidian e ChatGPT Desktop nao instalados."
  fi
}
