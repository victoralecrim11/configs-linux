#!/usr/bin/env bash
# Instala ferramentas e aplicativos de IA/notes quando solicitados, preservando binários existentes
# e registros de autenticação.
# Ferramentas de IA e notas para Dev Fullstack e Full.
# Valida se o comando de IA já está disponível antes de instalar outra cópia.
dev_ai_command_exists() (
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local executable="$1"
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export PATH="$HOME/.local/bin:$PATH"
  command -v "$executable" >/dev/null 2>&1 && return 0
  set +u
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -s "$NVM_DIR/nvm.sh" ]] || return 1
  # Carrega funções/variáveis do módulo indicado no Bash desta execução.
  source "$NVM_DIR/nvm.sh" --no-use
  nvm use default >/dev/null 2>&1 || return 1
  command -v "$executable" >/dev/null 2>&1
)

# Detecta a instalação Obsidian reaproveitável pelo perfil.
obsidian_installed() {
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v flatpak >/dev/null 2>&1 &&
    { flatpak info --user md.obsidian.Obsidian >/dev/null 2>&1 ||
      flatpak info --system md.obsidian.Obsidian >/dev/null 2>&1; }
}

# Instala Obsidian no escopo adequado sem substituir configuração pessoal.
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
# Disponibiliza entrada de menu na categoria de desenvolvimento sem reinstalar o app.
setup_obsidian_development_menu() {
  local data="${XDG_DATA_HOME:-$HOME/.local/share}" entry target
  target="$data/applications/md.obsidian.Obsidian.desktop"
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ ! -e "$target" && ! -L "$target" ]] || return 0
  # Percorre os itens disponíveis, usando entry como o elemento corrente de cada iteração.
  for entry in "$data/flatpak/exports/share/applications/md.obsidian.Obsidian.desktop" /var/lib/flatpak/exports/share/applications/md.obsidian.Obsidian.desktop; do
    [[ -r "$entry" ]] || continue
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p "$data/applications"
    (set -o noclobber; sed '/^Categories=/ { /Development;/! s/$/Development;/; }' "$entry" > "$target") || return 1
    # Define as permissões/identidade do recurso conforme a finalidade da etapa.
    chmod 0644 "$target"
    return 0
  done
}
# Verifica uma instalação Eclipse existente.
eclipse_installed() {
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v eclipse >/dev/null 2>&1 || {
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    command -v flatpak >/dev/null && { flatpak info --user org.eclipse.Java >/dev/null 2>&1 || flatpak info --system org.eclipse.Java >/dev/null 2>&1; }
  }
}
# Instala Eclipse por canal suportado quando solicitado pelo módulo de IA/Dev.
setup_eclipse() {
  eclipse_installed && return 0
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Instalar Eclipse IDE for Java Developers via Flathub (Flatpak comunitario)?" || return 0
  if flatpak_flathub_exists --user; then
    flatpak install --user -y flathub org.eclipse.Java
  elif flatpak_flathub_exists --system; then
    sudo flatpak install --system -y flathub org.eclipse.Java
  else
    warn "Flathub indisponivel para Eclipse."
  fi
}

# Instala a CLI Claude Code por meio do instalador previsto e preserva versões existentes.
setup_claude_code() {
  if dev_ai_command_exists claude; then info "Claude Code ja disponivel."; return 0; fi
  local installer
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  installer="$(mktemp)"
  # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
  curl --fail --show-error --location --retry 2 https://claude.ai/install.sh -o "$installer" ||
    { rm -f -- "$installer"; die "Falha ao baixar Claude Code."; }
  bash "$installer" || { rm -f -- "$installer"; die "Falha no instalador Claude Code."; }
  # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
  # acima.
  rm -f -- "$installer"
  dev_ai_command_exists claude || die "Claude Code nao encontrado apos instalacao."
  info "Claude Code instalado no usuario. Se necessario, inclua ~/.local/bin no PATH."
}

# Migra apenas o pacote npm global do Node padrão do NVM, sem tocar sessões/configurações.
setup_openclaude_npm() {
  local prefix="$1" old="$1/lib/node_modules/@gitlawb/openclaude/package.json" old_version=""
  if [[ ! -f "$old" && -x "$prefix/bin/openclaude" ]]; then
    info "OpenClaude ja disponivel; instalacao preservada."
    return 0
  fi
  [[ "$prefix" == "$NVM_DIR" || "$prefix" == "$NVM_DIR/"* ]] || { warn "OpenClaude: prefixo npm fora do NVM; preservado."; return 1; }
  node -e 'const [a,b,c]=process.versions.node.split(".").map(Number); process.exit(a>24||(a===24&&(b>22||(b===22&&c>=1)))?0:1)' ||
    { warn "OpenClaude requer Node >=24.22.1 (26 recomendado). Atualize o Node padrao via NVM antes de repetir --with-ai."; return 1; }
  if [[ -f "$old" ]]; then
    confirm "Migrar OpenClaude de @gitlawb para @twigpine (preserva sessoes e configuracoes)?" || return 1
    old_version="$(jq -er '.version' "$old")" || return 1
    [[ "$old_version" =~ ^[0-9]+\.[0-9]+\.[0-9]+([+-][0-9A-Za-z.-]+)?$ ]] || return 1
    # Consulta antes da remoção; os pacotes compartilham o mesmo binário, sem --force.
    npm view @twigpine/openclaude@latest version >/dev/null || return 1
    npm uninstall -g @gitlawb/openclaude || return 1
  fi
  if npm_config_engine_strict=true npm install -g @twigpine/openclaude@latest && [[ -x "$prefix/bin/openclaude" ]]; then return 0; fi
  # Se a migração falhar, tente restabelecer exatamente a versão anterior.
  if [[ -n "$old_version" ]]; then
    warn "Falha na migracao OpenClaude; tentando recuperar a versao anterior."
    npm uninstall -g @twigpine/openclaude || return 1
    npm install -g "@gitlawb/openclaude@$old_version" || warn "Recuperacao OpenClaude falhou; revise o log."
  fi
  return 1
}

# Detecta o pacote antigo no Node padrão sem lançar OpenClaude ou acessar a rede.
openclaude_legacy_npm() (
  set +u
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  [[ -s "$NVM_DIR/nvm.sh" ]] || return 1
  source "$NVM_DIR/nvm.sh" --no-use
  nvm use default >/dev/null 2>&1 || return 1
  local prefix
  prefix="$(npm prefix -g)" || return 1
  [[ -f "$prefix/lib/node_modules/@gitlawb/openclaude/package.json" ]]
)

# Instala apenas CLIs npm que faltam, usando Node/NVM compatível.
setup_npm_ai_tools() (
  set +u
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -s "$NVM_DIR/nvm.sh" ]] || die "NVM necessario para Codex e OpenClaude."
  # Carrega funções/variáveis do módulo indicado no Bash desta execução.
  source "$NVM_DIR/nvm.sh" --no-use
  nvm use default >/dev/null || die "Node padrao indisponivel."
  local executable package prefix failed=0 selected="${1:-all}"
  case "$selected" in all|openclaude|codex|opencode|gemini) ;; *) return 2 ;; esac
  prefix="$(npm prefix -g)" || die "Prefixo npm global indisponivel."
  # Nao escrever pacotes globais fora do NVM no modo de uma unica CLI.
  if [[ "$selected" != all && "$prefix" != "$NVM_DIR" && "$prefix" != "$NVM_DIR/"* ]]; then
    warn "Prefixo npm fora do NVM; preservado."; return 1
  fi
  if [[ "$selected" == all || "$selected" == openclaude ]]; then
    if ! setup_openclaude_npm "$prefix"; then warn "OpenClaude incompleto; perfil parcial."; failed=1; fi
  fi
  while read -r executable package; do
    [[ "$selected" == all || "$selected" == "$executable" ]] || continue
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
opencode opencode-ai
gemini @google/gemini-cli
PACKAGES
  return "$failed"
)

# Tenta instalar o aplicativo desktop pelo caminho autorizado para o backend.
setup_chatgpt_desktop() {
  if dev_ai_command_exists chatgpt; then info "ChatGPT Desktop ja disponivel."; return 0; fi
  local arch temp pkg simulation actual
  arch="$(uname -m)"
  # Seleciona a implementação aplicável ao valor de "$arch"; os demais casos seguem os seus próprios
  # caminhos.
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
    # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
    if [[ "$DISTRO_ID" != cachyos && "$DISTRO_ID" != arch ]]; then
      package_install_optional "ChatGPT Desktop (repositorios configurados)" chatgpt
      dev_ai_command_exists chatgpt || warn "ChatGPT Desktop: derivada Arch sem instalador homologado."
      return 0
    fi
    # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
    confirm "Instalar ChatGPT Desktop pelo script oficial OpenAI? Ele configura o repositorio assinado e executa upgrade completo do Pacman." ||
      die "Instalacao ChatGPT Desktop cancelada."
    # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
    temp="$(mktemp)"
    # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
    curl --proto '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
      https://persistent.oaistatic.com/codex-app-prod/linux/install-arch.sh -o "$temp" ||
      { rm -f -- "$temp"; die "Falha ao baixar instalador ChatGPT."; }
    sudo bash "$temp" || { rm -f -- "$temp"; die "Falha no instalador ChatGPT."; }
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -f -- "$temp"
  else
    # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
    if [[ "$DISTRO_BACKEND" == lmde || "$DISTRO_BACKEND" == mint ]]; then
      # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
      confirm "ChatGPT Desktop nao homologa Mint/LMDE. Tentar pacote Debian/Ubuntu com simulacao APT?" ||
        die "Instalacao ChatGPT Desktop cancelada."
    fi
    # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
    temp="$(mktemp -d)"
    pkg="$temp/chatgpt_$arch.deb"
    # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
    curl --proto '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
      "https://persistent.oaistatic.com/codex-app-prod/linux/deb/latest/chatgpt_$arch.deb" -o "$pkg" ||
      { rm -rf -- "$temp"; die "Falha ao baixar ChatGPT Desktop."; }
    actual="$(dpkg-deb --field "$pkg" Package)" || { rm -rf -- "$temp"; die "Pacote ChatGPT invalido."; }
    [[ "$actual" == chatgpt && "$(dpkg-deb --field "$pkg" Architecture)" == "$arch" ]] ||
      { rm -rf -- "$temp"; die "Pacote ChatGPT com nome ou arquitetura inesperados."; }
    # Define as permissões/identidade do recurso conforme a finalidade da etapa.
    chmod 0755 "$temp"
    simulation="$(LC_ALL=C apt-get --simulate install "$pkg" 2>&1)" ||
      { rm -rf -- "$temp"; die "Simulacao APT ChatGPT falhou: $simulation"; }
    if grep -Eq '^(Remv|Purg) ' <<< "$simulation"; then
      # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de
      # destino acima.
      rm -rf -- "$temp"
      die "APT removeria pacotes ao instalar ChatGPT."
    fi
    profile_apt_install install --no-remove -y "$pkg" || { rm -rf -- "$temp"; die "Falha ao instalar ChatGPT Desktop."; }
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -rf -- "$temp"
  fi
  dev_ai_command_exists chatgpt || die "ChatGPT Desktop nao encontrado apos instalacao."
}

# Claude Desktop is distinct from Claude Code. Preserve previous installations,
# including known community packaging, instead of replacing them.
# Verifica se Claude Desktop já está disponível.
claude_desktop_installed() {
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v claude-desktop >/dev/null 2>&1 ||
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    command -v claude-desktop-unofficial >/dev/null 2>&1 ||
    [[ -x "$HOME/.local/bin/claude-desktop" || -x "$HOME/.local/bin/claude-desktop-unofficial" ]]
}

# Verify exactly the primary Anthropic key documented for its Linux APT feed.
# Confere a identidade da chave do feed Claude Desktop.
claude_desktop_key_valid() {
  local fingerprint
  # Obtém o identificador de integridade/assinatura que será comparado antes de usar o artefato.
  fingerprint="$(gpg --batch --no-options --with-colons --show-keys "$1" 2>/dev/null |
    awk -F: '$1=="pub"{primary=1;next} $1=="fpr" && primary{print $10;primary=0}')" || return 1
  [[ "$fingerprint" == 31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE ]]
}

# Prepara fonte APT autenticada e simula a instalação Claude Desktop sem remoções.
setup_claude_desktop_apt() (
  local arch tmp keyring=/usr/share/keyrings/claude-desktop-archive-keyring.asc
  local source_file=/etc/apt/sources.list.d/claude-desktop.list
  arch="$(dpkg --print-architecture)" || die "Arquitetura APT desconhecida."
  # Seleciona a implementação aplicável ao valor de "$arch"; os demais casos seguem os seus próprios
  # caminhos.
  case "$arch" in amd64|arm64) ;; *) die "Claude Desktop oficial indisponivel para $arch." ;; esac
  # Seleciona a implementação aplicável ao valor de "${DISTRO_BACKEND:-}"; os demais casos seguem os
  # seus próprios caminhos.
  case "${DISTRO_BACKEND:-}" in
    debian|ubuntu)
      # Minimum supported release; no upper version pin on official stable feed.
      if [[ "$DISTRO_BACKEND" == debian ]]; then
        # Delega a operação ao gerenciador nativo; preserve as opções de validação e a política de
        # não remoção.
        dpkg --compare-versions "${DISTRO_VERSION:-0}" ge 12 || die "Claude Desktop exige Debian 12+."
      else
        # Delega a operação ao gerenciador nativo; preserve as opções de validação e a política de
        # não remoção.
        dpkg --compare-versions "${DISTRO_VERSION:-0}" ge 22.04 || die "Claude Desktop exige Ubuntu 22.04+."
      fi ;;
    mint|lmde) ;;
    *) die "Claude Desktop: derivada APT nao identificada como Debian, Ubuntu, Mint ou LMDE." ;;
  esac
  if ! grep -Rqs 'https://downloads.claude.ai/claude-desktop/apt/stable' /etc/apt/sources.list.d /etc/apt/sources.list 2>/dev/null; then
    local message="Adicionar repositorio APT oficial assinado da Anthropic para Claude Desktop beta?"
    # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
    if [[ "$DISTRO_BACKEND" == mint || "$DISTRO_BACKEND" == lmde ]]; then
      message+=" Mint/LMDE sao derivados; tentativa de compatibilidade sem homologacao separada."
    fi
    # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
    confirm "$message" || die "Repositorio Claude Desktop nao autorizado."
    package_install_safe "Assinatura Claude Desktop" curl ca-certificates gnupg
    # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
    tmp="$(mktemp -d)" || die "Nao foi possivel criar diretorio temporario."
    # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
    trap 'rm -rf -- "$tmp"' EXIT
    export GNUPGHOME="$tmp/gnupg"
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -m 700 "$GNUPGHOME" || die "Nao foi possivel criar chaveiro temporario."
    # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
    curl --proto '=https' --proto-redir '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
      --connect-timeout 15 --max-time 90 https://downloads.claude.ai/claude-desktop/key.asc -o "$tmp/key.asc" ||
      die "Falha ao baixar chave Claude Desktop."
    claude_desktop_key_valid "$tmp/key.asc" || die "Fingerprint da chave Claude Desktop divergente; nenhuma fonte adicionada."
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ ! -e "$source_file" && ! -L "$source_file" ]] || die "Fonte $source_file existente, revise sem sobrescrever."
    # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
    if [[ -e "$keyring" || -L "$keyring" ]]; then
      [[ ! -L "$keyring" ]] && claude_desktop_key_valid "$keyring" ||
        die "Chave Claude Desktop existente divergente; nao sobrescrevendo."
    else
      # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
      sudo install -m 0644 "$tmp/key.asc" "$keyring" || die "Falha ao instalar chave Claude Desktop."
    fi
    printf 'deb [arch=%s signed-by=%s] https://downloads.claude.ai/claude-desktop/apt/stable stable main\n' "$arch" "$keyring" > "$tmp/claude-desktop.list"
    # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
    sudo install -m 0644 "$tmp/claude-desktop.list" "$source_file" || die "Falha ao configurar fonte Claude Desktop."
    APT_UPDATED=0
  fi
  package_install_safe "Claude Desktop beta (APT, sem remocoes)" claude-desktop
  claude_desktop_installed || die "Claude Desktop nao encontrado apos instalacao."
)

# Seleciona o método de instalação Claude Desktop para a distro e sessão.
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
      # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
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

# Valida a versão mínima do Node usada pelo Desktop Commander.
desktop_commander_node_supported() {
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v node >/dev/null &&
    node -e 'const [a,b]=process.versions.node.split(".").map(Number); process.exit(a>22 || a===22 && b>=12 ? 0 : 1)' >/dev/null
}

# Confere o executável e os lançadores previstos para o Desktop Commander.
desktop_commander_installed() (
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -x "$HOME/.local/bin/desktop-commander-local" && -x "$HOME/.local/bin/desktop-commander-remote" ]] || return 1
  set +u
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -s "$NVM_DIR/nvm.sh" ]]; then
    # Carrega funções/variáveis do módulo indicado no Bash desta execução.
    source "$NVM_DIR/nvm.sh" --no-use
    nvm use default >/dev/null 2>&1 || return 1
  fi
  local prefix
  prefix="$(npm prefix -g)" && desktop_commander_node_supported && [[ -x "$prefix/bin/desktop-commander" ]]
)

# Instala a CLI e entradas local/remote; não pareia dispositivos nem altera credenciais.
setup_desktop_commander() (
  set +u
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -s "$NVM_DIR/nvm.sh" ]] || die "Desktop Commander requer NVM/Node.js."
  # Carrega funções/variáveis do módulo indicado no Bash desta execução.
  source "$NVM_DIR/nvm.sh" --no-use
  nvm use default >/dev/null || die "Node padrao indisponivel."
  desktop_commander_node_supported ||
    die "Desktop Commander requer Node.js >=22.12; atualize o Node padrao."
  local prefix
  prefix="$(npm prefix -g)" || die "Prefixo npm global indisponivel."
  if [[ ! -x "$prefix/bin/desktop-commander" ]]; then
    npm install -g @wonderwhy-er/desktop-commander || die "Falha ao instalar Desktop Commander."
  fi
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -x "$prefix/bin/desktop-commander" ]] || die "Executavel global Desktop Commander indisponivel."
  local mode target desktop launcher="${PROJECT_ROOT:?}/scripts/desktop-commander-launcher.sh"
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p -- "$HOME/.local/bin" || die "Nao foi possivel criar ~/.local/bin."
  # Percorre os itens disponíveis, usando mode como o elemento corrente de cada iteração.
  for mode in local remote; do
    target="$HOME/.local/bin/desktop-commander-$mode"
    # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
    if [[ -e "$target" || -L "$target" ]]; then
      # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
      if [[ -f "$target" && ! -L "$target" && "$(sha256sum "$target" | cut -d" " -f1)" == 6c4e0fa94c89e66e10678a259474b0276132536b2ea4a5c1941a96bd5d211d0f ]]; then
        # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
        install -m 0755 "$launcher" "$target" || die "Falha ao atualizar launcher original."
      else
        # Barreira de segurança: condições inválidas encerram a operação antes das próximas
        # alterações.
        [[ -x "$target" ]] && cmp -s "$launcher" "$target" || die "Launcher $target preexistente; preservado."
      fi
    else
      # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
      install -m 0755 "$launcher" "$target" || die "Falha ao instalar launcher Desktop Commander."
    fi
  done
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "${DESKTOP_KIND:-other}" != other ]]; then
    # Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
    desktop="${XDG_DATA_HOME:-$HOME/.local/share}/applications/linux-hybrid-desktop-commander.desktop"
    # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
    if [[ ! -e "$desktop" && ! -L "$desktop" ]]; then
      # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
      mkdir -p -- "$(dirname "$desktop")" || die "Nao foi possivel criar pasta de aplicativos."
      # Executa o bloco Python incorporado; seus argumentos são passados pelo Bash, não interpolados
      # como código.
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

# Agrupa as ferramentas de IA opcionais e relata falhas de cada componente.
setup_dev_ai_tools() {
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v curl >/dev/null; then setup_claude_code; else warn "Claude Code: curl indisponivel."; fi
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -s "${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}/nvm.sh" || -s "$HOME/.nvm/nvm.sh" ]]; then
    setup_npm_ai_tools || warn "Uma ou mais CLIs npm incompletas; consulte --verify-profile."
  else
    warn "Codex/OpenClaude: NVM indisponivel."
  fi
  setup_desktop_commander || warn "Desktop Commander incompleto; consulte o log e repita o perfil."
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "${DESKTOP_KIND:-other}" != other ]]; then
    setup_claude_desktop || warn "Claude Desktop incompleto; consulte o log e repita o perfil."
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
    if command -v flatpak >/dev/null; then setup_obsidian; setup_obsidian_development_menu || warn "Menu Obsidian nao atualizado."; setup_eclipse || warn "Eclipse incompleto."; else warn "Obsidian: Flatpak indisponivel."; fi
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
    if command -v curl >/dev/null; then setup_chatgpt_desktop; else warn "ChatGPT Desktop: curl indisponivel."; fi
  else
    warn "Sem desktop identificado: Obsidian, Claude Desktop e ChatGPT Desktop nao instalados."
  fi
}
