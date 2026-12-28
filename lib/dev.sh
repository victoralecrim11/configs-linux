#!/usr/bin/env bash
# Pacotes para desenvolvimento: catalogo APT comum; extras sao opt-in.
dotnet_sdk_available() {
  local major="$1" executable="${2:-dotnet}" sdks runtimes
  [[ "$major" == 10 || "$major" == 11 ]] || return 2
  command -v "$executable" >/dev/null || return 1
  sdks="$("$executable" --list-sdks 2>/dev/null)" || return 1
  runtimes="$("$executable" --list-runtimes 2>/dev/null)" || return 1
  grep -q "^${major}\." <<< "$sdks" &&
    grep -q "^Microsoft\.NETCore\.App ${major}\." <<< "$runtimes" &&
    grep -q "^Microsoft\.AspNetCore\.App ${major}\." <<< "$runtimes"
}
dotnet10_available() {
  if (( $# )); then dotnet_sdk_available 10 "$1"
  else dotnet_sdk_available 10 /usr/bin/dotnet || dotnet_sdk_available 10 dotnet; fi
}
setup_dotnet10() {
  local -a packages=(dotnet-sdk-10.0 dotnet-runtime-10.0 aspnetcore-runtime-10.0)
  local candidate tmp pkg
  if [[ "$DISTRO_BACKEND" == debian && "$DISTRO_VERSION" =~ ^13(\.|$) || "$DISTRO_BACKEND" == lmde && "$DISTRO_VERSION" =~ ^7(\.|$) ]]; then
    apt_update
    candidate="$(LC_ALL=C apt-cache policy dotnet-sdk-10.0 | awk '/Candidate:/{print $2;exit}')"
    if [[ -z "$candidate" || "$candidate" == "(none)" ]]; then
      confirm "Adicionar feed Microsoft Debian 13 para .NET 10? (LMDE nao e homologado separadamente pela Microsoft.)" ||
        { warn "Repositorio Microsoft nao autorizado; .NET sera verificado no inventario."; return 0; }
      package_install_safe "Ferramentas de instalacao .NET" curl ca-certificates
      tmp="$(mktemp --suffix=.deb)"
      curl --fail --show-error --location --retry 2 https://packages.microsoft.com/config/debian/13/packages-microsoft-prod.deb -o "$tmp" ||
        { rm -f -- "$tmp"; die "Falha ao baixar pacote Microsoft."; }
      pkg="$(dpkg-deb --field "$tmp" Package 2>/dev/null || true)"
      [[ "$pkg" == packages-microsoft-prod ]] ||
        { rm -f -- "$tmp"; die "Pacote Microsoft inesperado."; }
      profile_dpkg_install -i "$tmp" || { rm -f -- "$tmp"; die "Falha ao configurar feed Microsoft."; }
      rm -f -- "$tmp"
      APT_UPDATED=0
    fi
  fi
  package_install_optional ".NET SDK e runtimes 10" "${packages[@]}"
  dotnet10_available || warn ".NET SDK/runtime 10 ou ASP.NET Core 10 indisponivel; perfil parcial."
}

# Installer umask 077 must not make a public APT source invisible to apt-cache.
vscode_apt_source_text() {
  printf 'Types: deb\nURIs: https://packages.microsoft.com/repos/code\nSuites: stable\nComponents: main\nArchitectures: %s\nSigned-By: %s\n' "$1" "$2"
}
vscode_apt_source_repair() {
  local source_file="$1" expected="$2"
  [[ -f "$source_file" && ! -L "$source_file" ]] || die "Fonte VS Code nao e arquivo regular."
  sudo cmp -s "$expected" "$source_file" || die "Fonte VS Code existente possui conteudo diferente; preservada."
  sudo chmod 0644 "$source_file" || die "Falha ao corrigir permissoes da fonte VS Code."
  [[ -r "$source_file" ]] || die "Fonte VS Code continua inacessivel."
}
setup_vscode_apt_source() (
  local source_file=/etc/apt/sources.list.d/vscode-hybrid.sources key_file=/usr/share/keyrings/vscode-microsoft.gpg arch tmp
  arch="$(dpkg --print-architecture)" || die "Arquitetura desconhecida."
  tmp="$(mktemp -d)" || die "Falha ao criar diretorio temporario."
  trap 'rm -rf -- "$tmp"' EXIT
  vscode_apt_source_text "$arch" "$key_file" > "$tmp/vscode.sources"
  if [[ -e "$source_file" || -L "$source_file" ]]; then
    vscode_apt_source_repair "$source_file" "$tmp/vscode.sources"
    [[ -s "$key_file" && -r "$key_file" ]] || die "Chave do repositorio VS Code ausente ou ilegivel."
    info "Fonte VS Code existente: permissao 0644 verificada."
    return 0
  fi
  if sudo grep -Rqs 'packages.microsoft.com/repos/code' /etc/apt/sources.list.d/ /etc/apt/sources.list 2>/dev/null; then
    info "Repositorio VS Code ja configurado por outra fonte APT."
    return 0
  fi
  curl --proto '=https' --proto-redir '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
    https://packages.microsoft.com/keys/microsoft.asc -o "$tmp/microsoft.asc" || die "Falha ao obter chave de assinatura do VS Code."
  gpg --batch --dearmor -o "$tmp/microsoft.gpg" "$tmp/microsoft.asc" || die "Chave VS Code invalida."
  if [[ -e "$key_file" || -L "$key_file" ]]; then
    [[ -f "$key_file" && ! -L "$key_file" ]] && cmp -s "$key_file" "$tmp/microsoft.gpg" || die "Chave VS Code existente possui conteudo diferente; preservada."
  else
    sudo install -m 0644 "$tmp/microsoft.gpg" "$key_file" || die "Nao foi possivel instalar chave VS Code."
  fi
  sudo install -m 0644 "$tmp/vscode.sources" "$source_file" || die "Falha ao adicionar repositorio VS Code."
  [[ -r "$source_file" ]] || die "Fonte VS Code inacessivel."
)
# An executable is already unpacked before dpkg completes postinst. Do not
# count a half-configured APT package as installed, even if code --version works.
vscode_installed() {
  local status
  if [[ "$(package_family)" == apt ]] && status="$(dpkg-query -W -f='${Status}' code 2>/dev/null)"; then
    case "$status" in
      *' ok installed'|*' ok config-files'|*' ok not-installed') ;;
      *) return 1 ;;
    esac
  fi
  dev_ai_command_exists code
}
vscode_debconf_prepare() {
  # Our own signed APT source is already configured. Do not let the package
  # add a redundant source or an unrequested optional Copilot launcher.
  printf '%s\n' 'code code/add-microsoft-repo boolean false' 'code code/add-copilot-command boolean false' |
    sudo debconf-set-selections || die "Falha ao preparar respostas do instalador VS Code."
}
setup_vscode() {
  if [[ "$(package_family)" == pacman ]]; then
    if has_package code; then
      info "VS Code Microsoft ja instalado via AUR."
      return 0
    fi
    if package_pick code >/dev/null; then
      package_install_safe "VS Code" code
    elif [[ "$DISTRO_BACKEND" == cachyos ]] || command -v paru >/dev/null || command -v yay >/dev/null; then
      aur_install_confirmed visual-studio-code-bin
    else
      warn "VS Code indisponivel: instale um helper AUR autorizado ou o pacote oficial."
    fi
    return 0
  fi
  if vscode_installed; then
    info "VS Code ja disponivel."
    return 0
  fi
  if [[ "$(package_family)" != apt ]]; then
    package_install_optional "Visual Studio Code (repositorios configurados)" code
    command -v code >/dev/null || warn "VS Code indisponivel; instale pelo repositorio RPM oficial, se compativel."
    return 0
  fi
  confirm "Adicionar repositorio da Microsoft para VS Code?" ||
    die "Repositorio VS Code nao autorizado."
  package_install_safe "Ferramentas de assinatura" curl gnupg ca-certificates
  setup_vscode_apt_source || die "Falha ao preparar fonte oficial VS Code."
  APT_UPDATED=0
  vscode_debconf_prepare
  package_install_safe "Visual Studio Code" code
  vscode_installed || die "VS Code nao instalado ou configuracao de pacote incompleta."
}

# NVM oficial, instalado no HOME do usuario (sem sudo).
setup_nvm() (
  set +u
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  if [[ ! -s "$NVM_DIR/nvm.sh" ]]; then
    confirm "Instalar NVM oficial (v0.40.3) no diretorio do usuario?" ||
      die "Instalacao NVM cancelada."
    local tmp
    tmp="$(mktemp)"
    curl --fail --show-error --location --retry 2 \
      https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh -o "$tmp" ||
      { rm -f -- "$tmp"; die "Falha ao baixar NVM."; }
    PROFILE=/dev/null bash "$tmp" ||
      { rm -f -- "$tmp"; die "Falha ao instalar NVM."; }
    rm -f -- "$tmp"
  fi
  source "$NVM_DIR/nvm.sh" --no-use
  # Preserve an already working user-selected default, instead of downloading
  # a newer LTS and duplicating its global npm packages on every rerun.
  if ! nvm use default >/dev/null 2>&1 || [[ "$(command -v node)" != "$NVM_DIR/"* ]] || ! command -v npm >/dev/null; then
    nvm install --lts || die "Falha ao instalar Node.js LTS."
    if [[ "$(nvm version default)" == N/A ]]; then
      nvm alias default 'lts/*' || die "Falha ao configurar Node padrao."
    fi
    nvm use default || die "Falha ao ativar Node padrao."
  fi
  node --version && npm --version || die "Node/npm indisponiveis."
  local rc
  for rc in "$HOME/.bashrc" "${ZDOTDIR:-$HOME}/.zshrc"; do
    if ! grep -Fqs 'nvm.sh' "$rc"; then
      printf '\n# NVM (linux-hybrid)\nexport NVM_DIR=%q\n[ ! -s "$NVM_DIR/nvm.sh" ] || . "$NVM_DIR/nvm.sh"\n' "$NVM_DIR" >> "$rc"
    fi
  done
  if [[ "${SHELL##*/}" == fish ]]; then
    warn "Fish nao suporta NVM nativamente. Use bash para executar nvm, node e npm."
  fi
)

developer_packages() {
  local extras="${1:-none}"
  printf '%s\n' git curl wget ca-certificates unzip jq python3 gh distrobox podman
  if profile_has "$extras" native-stack; then
    case "${DISTRO_BACKEND:-}" in
      fedora|dnf|zypper) printf '%s\n' gcc gcc-c++ make ;;
      *) printf '%s\n' build-essential ;;
    esac
    printf '%s\n' openjdk-21-jdk maven pipx
  fi
  if profile_has "$extras" native-stack || profile_has "$extras" ai; then
    printf '%s\n' python3-pip python3-venv
  fi
}
setup_developer() {
  local extras="${1:-none}"
  info "Preparando ferramentas Developer no $DISTRO_NAME"
  local -a packages
  mapfile -t packages < <(developer_packages "$extras")
  package_install_optional "Developer" "${packages[@]}"
  if command -v curl >/dev/null; then
    setup_nvm || die "Falha na configuracao NVM."
    setup_mise || warn "Mise incompleto; consulte --verify-profile."
    if ! profile_has "$extras" dotnet; then
      setup_dotnet_user || warn "SDK .NET no HOME incompleto; consulte --verify-profile."
    fi
    if profile_has "$extras" dotnet11; then setup_dotnet_user 11 || warn "SDK .NET 11 incompleto; consulte --verify-profile."; fi
    if profile_has "$extras" nix; then setup_nix || warn "Nix incompleto; consulte --verify-profile."; fi
  else warn "Curl indisponivel: NVM/Mise/Nix nao instalados."; fi
  if profile_has "$extras" node; then package_install_optional "Node.js (pacotes da distribuicao)" nodejs npm; fi
  if profile_has "$extras" docker; then (setup_docker) || warn "Docker incompleto; consulte --verify-profile."; fi
  if profile_has "$extras" virtualbox; then (setup_virtualbox) || warn "VirtualBox incompleto; consulte --verify-profile."; fi
  if profile_has "$extras" vscode; then (setup_vscode) || warn "VS Code incompleto; consulte --verify-profile."; fi
  info "Ambiente Developer processado (pacotes indisponiveis foram reportados)."
}
