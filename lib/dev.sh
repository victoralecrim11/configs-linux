#!/usr/bin/env bash
# Monta a base de desenvolvimento, NVM e módulos .NET/VS Code nativos; reutiliza toolchains
# compatíveis.
# Pacotes para desenvolvimento: catalogo APT comum; extras sao opt-in.
# Verifica SDK e ambos runtimes da versão major solicitada; apenas achar dotnet no PATH não basta.
dotnet_sdk_available() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local major="$1" executable="${2:-dotnet}" sdks runtimes
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$major" == 10 || "$major" == 11 ]] || return 2
  command -v "$executable" >/dev/null || return 1
  sdks="$("$executable" --list-sdks 2>/dev/null)" || return 1
  runtimes="$("$executable" --list-runtimes 2>/dev/null)" || return 1
  grep -q "^${major}\." <<< "$sdks" &&
    grep -q "^Microsoft\.NETCore\.App ${major}\." <<< "$runtimes" &&
    grep -q "^Microsoft\.AspNetCore\.App ${major}\." <<< "$runtimes"
}
# Consulta a disponibilidade funcional do SDK e runtimes .NET 10.
dotnet10_available() {
  if (( $# )); then dotnet_sdk_available 10 "$1"
  else dotnet_sdk_available 10 /usr/bin/dotnet || dotnet_sdk_available 10 dotnet; fi
}
# Instala .NET 10 nativo pelo backend compatível, evitando duplicar uma instalação já válida.
setup_dotnet10() {
  local -a packages=(dotnet-sdk-10.0 dotnet-runtime-10.0 aspnetcore-runtime-10.0)
  local candidate tmp pkg
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "$DISTRO_BACKEND" == debian && "$DISTRO_VERSION" =~ ^13(\.|$) || "$DISTRO_BACKEND" == lmde && "$DISTRO_VERSION" =~ ^7(\.|$) ]]; then
    apt_update
    candidate="$(LC_ALL=C apt-cache policy dotnet-sdk-10.0 | awk '/Candidate:/{print $2;exit}')"
    if [[ -z "$candidate" || "$candidate" == "(none)" ]]; then
      # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
      confirm "Adicionar feed Microsoft Debian 13 para .NET 10? (LMDE nao e homologado separadamente pela Microsoft.)" ||
        { warn "Repositorio Microsoft nao autorizado; .NET sera verificado no inventario."; return 0; }
      package_install_safe "Ferramentas de instalacao .NET" curl ca-certificates
      # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
      tmp="$(mktemp --suffix=.deb)"
      # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
      curl --fail --show-error --location --retry 2 https://packages.microsoft.com/config/debian/13/packages-microsoft-prod.deb -o "$tmp" ||
        { rm -f -- "$tmp"; die "Falha ao baixar pacote Microsoft."; }
      pkg="$(dpkg-deb --field "$tmp" Package 2>/dev/null || true)"
      [[ "$pkg" == packages-microsoft-prod ]] ||
        { rm -f -- "$tmp"; die "Pacote Microsoft inesperado."; }
      profile_dpkg_install -i "$tmp" || { rm -f -- "$tmp"; die "Falha ao configurar feed Microsoft."; }
      # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de
      # destino acima.
      rm -f -- "$tmp"
      APT_UPDATED=0
    fi
  fi
  package_install_optional ".NET SDK e runtimes 10" "${packages[@]}"
  dotnet10_available || warn ".NET SDK/runtime 10 ou ASP.NET Core 10 indisponivel; perfil parcial."
}

# Installer umask 077 must not make a public APT source invisible to apt-cache.
# Gera a definição esperada da fonte VS Code para comparação e instalação.
vscode_apt_source_text() {
  printf 'Types: deb\nURIs: https://packages.microsoft.com/repos/code\nSuites: stable\nComponents: main\nArchitectures: %s\nSigned-By: %s\n' "$1" "$2"
}
# Repara somente condições conhecidas da fonte Microsoft sem sobrescrever fontes personalizadas.
vscode_apt_source_repair() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local source_file="$1" expected="$2"
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -f "$source_file" && ! -L "$source_file" ]] || die "Fonte VS Code nao e arquivo regular."
  sudo cmp -s "$expected" "$source_file" || die "Fonte VS Code existente possui conteudo diferente; preservada."
  sudo chmod 0644 "$source_file" || die "Falha ao corrigir permissoes da fonte VS Code."
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -r "$source_file" ]] || die "Fonte VS Code continua inacessivel."
}
# Configura o feed Microsoft validado quando necessário.
setup_vscode_apt_source() (
  local source_file=/etc/apt/sources.list.d/vscode-hybrid.sources key_file=/usr/share/keyrings/vscode-microsoft.gpg arch tmp
  arch="$(dpkg --print-architecture)" || die "Arquitetura desconhecida."
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  tmp="$(mktemp -d)" || die "Falha ao criar diretorio temporario."
  # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
  trap 'rm -rf -- "$tmp"' EXIT
  vscode_apt_source_text "$arch" "$key_file" > "$tmp/vscode.sources"
  # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
  if [[ -e "$source_file" || -L "$source_file" ]]; then
    vscode_apt_source_repair "$source_file" "$tmp/vscode.sources"
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ -s "$key_file" && -r "$key_file" ]] || die "Chave do repositorio VS Code ausente ou ilegivel."
    info "Fonte VS Code existente: permissao 0644 verificada."
    return 0
  fi
  # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
  # ocorreu.
  if sudo grep -Rqs 'packages.microsoft.com/repos/code' /etc/apt/sources.list.d/ /etc/apt/sources.list 2>/dev/null; then
    info "Repositorio VS Code ja configurado por outra fonte APT."
    return 0
  fi
  # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
  curl --proto '=https' --proto-redir '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
    https://packages.microsoft.com/keys/microsoft.asc -o "$tmp/microsoft.asc" || die "Falha ao obter chave de assinatura do VS Code."
  gpg --batch --dearmor -o "$tmp/microsoft.gpg" "$tmp/microsoft.asc" || die "Chave VS Code invalida."
  # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
  if [[ -e "$key_file" || -L "$key_file" ]]; then
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ -f "$key_file" && ! -L "$key_file" ]] && cmp -s "$key_file" "$tmp/microsoft.gpg" || die "Chave VS Code existente possui conteudo diferente; preservada."
  else
    # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
    sudo install -m 0644 "$tmp/microsoft.gpg" "$key_file" || die "Nao foi possivel instalar chave VS Code."
  fi
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  sudo install -m 0644 "$tmp/vscode.sources" "$source_file" || die "Falha ao adicionar repositorio VS Code."
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -r "$source_file" ]] || die "Fonte VS Code inacessivel."
)
# An executable is already unpacked before dpkg completes postinst. Do not
# count a half-configured APT package as installed, even if code --version works.
# Detecta a presença de VS Code antes de consultar ou instalar pacote.
vscode_installed() {
  local status
  if [[ "$(package_family)" == apt ]] && status="$(dpkg-query -W -f='${Status}' code 2>/dev/null)"; then
    # Seleciona a implementação aplicável ao valor de "$status"; os demais casos seguem os seus
    # próprios caminhos.
    case "$status" in
      *' ok installed'|*' ok config-files'|*' ok not-installed') ;;
      *) return 1 ;;
    esac
  fi
  dev_ai_command_exists code
}
# Prepara a resposta do pacote VS Code para evitar duplicação de repositório.
vscode_debconf_prepare() {
  # Our own signed APT source is already configured. Do not let the package
  # add a redundant source or an unrequested optional Copilot launcher.
  printf '%s\n' 'code code/add-microsoft-repo boolean false' 'code code/add-copilot-command boolean false' |
    sudo debconf-set-selections || die "Falha ao preparar respostas do instalador VS Code."
}
# Instala o editor opcional pelo método suportado, mantendo extensões e configurações pessoais.
setup_vscode() {
  if [[ "$(package_family)" == pacman ]]; then
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
    if has_package code; then
      info "VS Code Microsoft ja instalado via AUR."
      return 0
    fi
    if package_pick code >/dev/null; then
      package_install_safe "VS Code" code
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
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
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    command -v code >/dev/null || warn "VS Code indisponivel; instale pelo repositorio RPM oficial, se compativel."
    return 0
  fi
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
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
# Instala NVM e Node LTS no usuário normal e preserva cópias anteriores.
setup_nvm() (
  set +u
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -s "$NVM_DIR/nvm.sh" ]]; then
    # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
    confirm "Instalar NVM oficial (v0.40.3) no diretorio do usuario?" ||
      die "Instalacao NVM cancelada."
    local tmp
    # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
    tmp="$(mktemp)"
    # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
    curl --fail --show-error --location --retry 2 \
      https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh -o "$tmp" ||
      { rm -f -- "$tmp"; die "Falha ao baixar NVM."; }
    PROFILE=/dev/null bash "$tmp" ||
      { rm -f -- "$tmp"; die "Falha ao instalar NVM."; }
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -f -- "$tmp"
  fi
  # Carrega funções/variáveis do módulo indicado no Bash desta execução.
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
  # Percorre os itens disponíveis, usando rc como o elemento corrente de cada iteração.
  for rc in "$HOME/.bashrc" "${ZDOTDIR:-$HOME}/.zshrc"; do
    if ! grep -Fqs 'nvm.sh' "$rc"; then
      printf '\n# NVM (linux-hybrid)\nexport NVM_DIR=%q\n[ ! -s "$NVM_DIR/nvm.sh" ] || . "$NVM_DIR/nvm.sh"\n' "$NVM_DIR" >> "$rc"
    fi
  done
  if [[ "${SHELL##*/}" == fish ]]; then
    warn "Fish nao suporta NVM nativamente. Use bash para executar nvm, node e npm."
  fi
)

# Rider standalone oficial, no HOME (sem Toolbox, Snap, autostart ou sudo).
rider_installed() {
  command -v rider >/dev/null 2>&1 || [[ -x "$HOME/.local/bin/rider" ]] ||
    [[ -x "$HOME/.local/opt/configs-linux-rider/bin/rider.sh" ]]
}

# Seleciona a arquitetura e valida os URLs fornecidos pelo catálogo estável.
rider_arch() {
  case "$1" in x86_64) echo linux ;; aarch64|arm64) echo linuxARM64 ;; *) return 1 ;; esac
}
rider_fetch() {
  curl --proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL --retry 2 --connect-timeout 20 "$1" -o "$2"
}
setup_rider() (
  local arch root dest launcher desktop tmp url checksum digest="" actual app
  root="$HOME/.local/opt"
  dest="$root/configs-linux-rider"
  launcher="$HOME/.local/bin/rider"
  desktop="$HOME/.local/share/applications/configs-linux-rider.desktop"
  if rider_installed; then info "JetBrains Rider ja disponivel; preservado."; return 0; fi
  arch="$(rider_arch "$(uname -m)")" || { warn "Rider: arquitetura nao suportada."; return 1; }
  # Não substitui arquivos/links ou uma instalação incompleta do usuário.
  if [[ -e "$dest" || -L "$dest" || -e "$launcher" || -L "$launcher" || -e "$desktop" || -L "$desktop" ]]; then
    warn "Rider: destino existente; preservado. Revise a instalacao manualmente."
    return 1
  fi
  # O Exec do arquivo desktop não pode conter metacaracteres não escapados.
  [[ "$HOME" != *\"* && "$HOME" != *\\* && "$HOME" != *'$'* && "$HOME" != *'`'* && "$HOME" != *%* && "$HOME" != *$'\n'* && "$HOME" != *$'\r'* ]] || { warn "Rider: caminho HOME nao suportado pelo atalho."; return 1; }
  confirm "Baixar JetBrains Rider estavel oficial no HOME (IDE de varios GB)?" || return 1
  mkdir -p "$root" "$HOME/.local/bin" "$(dirname "$desktop")" || return 1
  tmp="$(mktemp -d "$root/.rider-XXXXXXXX")" || return 1
  trap 'rm -rf -- "$tmp"' EXIT
  rider_fetch 'https://data.services.jetbrains.com/products/releases?code=RD&latest=true&type=release' "$tmp/releases.json" || return 1
  url="$(jq -er --arg arch "$arch" '.RD[0].downloads[$arch].link' "$tmp/releases.json")" || return 1
  checksum="$(jq -er --arg arch "$arch" '.RD[0].downloads[$arch].checksumLink' "$tmp/releases.json")" || return 1
  # A URL e o checksum precisam apontar para a distribuição oficial, não para uma origem arbitrária.
  [[ "$url" == https://download.jetbrains.com/rider/*.tar.gz && "$checksum" == "$url.sha256" ]] || { warn "Rider: URLs de release inesperados."; return 1; }
  rider_fetch "$checksum" "$tmp/sha256" || return 1
  read -r digest _ < "$tmp/sha256" || [[ -n "$digest" ]] || return 1
  [[ "$digest" =~ ^[[:xdigit:]]{64}$ ]] || { warn "Rider: checksum invalido."; return 1; }
  rider_fetch "$url" "$tmp/rider.tar.gz" || return 1
  actual="$(sha256sum "$tmp/rider.tar.gz")" || return 1
  [[ "${actual%% *}" == "${digest,,}" ]] || { warn "Rider: checksum divergente."; return 1; }
  mkdir "$tmp/extract" || return 1
  tar -xzf "$tmp/rider.tar.gz" --no-same-owner --no-same-permissions -C "$tmp/extract" || return 1
  # Confirma o produto e binário da distribuição antes de movê-la para um diretório limpo.
  local -a candidates=()
  for app in "$tmp/extract"/*; do
    [[ -d "$app" && ! -L "$app" && -x "$app/bin/rider.sh" ]] || continue
    jq -e '.productCode == "RD"' "$app/product-info.json" >/dev/null 2>&1 || continue
    candidates+=("$app")
  done
  (( ${#candidates[@]} == 1 )) || { warn "Rider: arquivo oficial sem produto esperado."; return 1; }
  printf '[Desktop Entry]\nType=Application\nName=JetBrains Rider\nExec="%s" %%F\nIcon=%s/bin/rider.svg\nTerminal=false\nCategories=Development;IDE;\n' "$launcher" "$dest" > "$tmp/rider.desktop" || return 1
  chmod 0644 "$tmp/rider.desktop" || return 1
  # Publica sem sobrescrever nada, mesmo se outra execução criou os destinos.
  mv -T --no-clobber -- "${candidates[0]}" "$dest" || return 1
  [[ ! -e "${candidates[0]}" ]] || return 1
  ln -s -- "$dest/bin/rider.sh" "$launcher" || return 1
  (set -o noclobber; cat "$tmp/rider.desktop" > "$desktop") || { warn "Rider instalado, mas atalho de menu nao criado."; return 1; }
  chmod 0644 "$desktop" || return 1
  info "JetBrains Rider instalado. Abra pelo menu ou $launcher."
)

# Eclipse Theia IDE: distribuição estável oficial AppImage, sem serviço ou novo feed.
theia_installed() {
  local dest="$HOME/.local/opt/configs-linux-theia/TheiaIDE.AppImage"
  local launcher="$HOME/.local/bin/theia"
  local desktop="$HOME/.local/share/applications/configs-linux-theia.desktop"
  # Uma instalação gerenciada parcial não é confundida com uma IDE pronta.
  if [[ -e "$dest" || -L "$dest" ]]; then
    [[ -x "$dest" && -x "$launcher" && -f "$desktop" ]] && return 0
    return 1
  fi
  command -v theia >/dev/null 2>&1 || command -v theia-ide >/dev/null 2>&1 ||
    [[ -x "$launcher" ]]
}

theia_fetch() {
  local url="$1" dest="$2" filename
  local -a opts=(--proto '=https' --proto-redir '=https' --tlsv1.2 -fsSL --retry 2 --connect-timeout 20)
  curl "${opts[@]}" "$url" -o "$dest" && return 0
  # Fallback para o seletor oficial de mirrors, como no botão de download do projeto.
  filename="${url##*/}"
  case "$filename" in TheiaIDE.AppImage|latest-linux.yml) ;; *) return 1 ;; esac
  curl "${opts[@]}" "https://www.eclipse.org/downloads/download.php?file=/theia/ide/latest/linux/$filename&r=1" -o "$dest"
}

setup_theia() (
  local root="$HOME/.local/opt" launcher="$HOME/.local/bin/theia"
  local desktop="$HOME/.local/share/applications/configs-linux-theia.desktop"
  local dest="$root/configs-linux-theia" tmp digest actual path
  local base='https://download.eclipse.org/theia/ide/latest/linux'
  if theia_installed; then info "Eclipse Theia ja disponivel; preservado."; return 0; fi
  [[ "$(uname -m)" == x86_64 ]] || { warn "Theia: AppImage Linux x86_64; arquitetura nao suportada."; return 1; }
  # Não sobrescreve instalações manuais, atalhos ou links de terceiros.
  for path in "$dest" "$launcher" "$desktop"; do
    if [[ -e "$path" || -L "$path" ]]; then warn "Theia: destino existente; preservado: $path"; return 1; fi
  done
  [[ "$HOME" != *\"* && "$HOME" != *\\* && "$HOME" != *'$'* && "$HOME" != *'`'* && "$HOME" != *%* && "$HOME" != *$'\n'* && "$HOME" != *$'\r'* ]] ||
    { warn "Theia: caminho HOME nao suportado pelo atalho."; return 1; }
  confirm "Baixar Eclipse Theia IDE estavel oficial (~400 MB) no HOME?" || return 1
  mkdir -p "$root" "$(dirname "$launcher")" "$(dirname "$desktop")" || return 1
  tmp="$(mktemp -d "$root/.theia-XXXXXXXX")" || return 1
  trap 'rm -rf -- "$tmp"' EXIT
  # Electron Builder publica o SHA-512 em base64 no manifesto oficial da mesma release.
  theia_fetch "$base/latest-linux.yml" "$tmp/latest-linux.yml" || return 1
  path="$(awk '/^path: / {print $2}' "$tmp/latest-linux.yml")"
  digest="$(awk '/^sha512: / {print $2}' "$tmp/latest-linux.yml")"
  [[ "$path" == TheiaIDE.AppImage && "$digest" =~ ^[A-Za-z0-9+/]{86}==$ ]] ||
    { warn "Theia: manifesto oficial inesperado."; return 1; }
  mkdir "$tmp/app" || return 1
  theia_fetch "$base/TheiaIDE.AppImage" "$tmp/app/TheiaIDE.AppImage" || return 1
  actual="$(sha512sum "$tmp/app/TheiaIDE.AppImage")" || return 1
  actual="$(python3 -c 'import base64, sys; print(base64.b64encode(bytes.fromhex(sys.argv[1])).decode())' "${actual%% *}")" || return 1
  [[ "$actual" == "$digest" ]] || { warn "Theia: checksum SHA-512 divergente."; return 1; }
  # Confere assinatura ELF e marcador AppImage tipo 2, antes de marcar executável.
  [[ "$(od -An -tx1 -N4 "$tmp/app/TheiaIDE.AppImage" | tr -d ' \n')" == 7f454c46 &&
     "$(od -An -tx1 -j8 -N3 "$tmp/app/TheiaIDE.AppImage" | tr -d ' \n')" == 414902 ]] ||
    { warn "Theia: download nao e AppImage tipo 2."; return 1; }
  chmod 0755 "$tmp/app/TheiaIDE.AppImage" || return 1
  # O fallback do AppImage evita instalar FUSE 2 se o sistema não o tiver.
  # Nenhuma opção que desative o sandbox do Electron é utilizada.
  {
    printf '#!/usr/bin/env bash\napp=%q\n' "$dest/TheiaIDE.AppImage"
    cat <<'LAUNCHER'
if [[ ! -r /dev/fuse || ! -w /dev/fuse ]] || ! (ldconfig -p 2>/dev/null | grep -F 'libfuse.so.2' >/dev/null); then
  export APPIMAGE_EXTRACT_AND_RUN=1
fi
exec "$app" "$@"
LAUNCHER
  } > "$tmp/theia" || return 1
  chmod 0755 "$tmp/theia" || return 1
  printf '[Desktop Entry]\nType=Application\nName=Eclipse Theia IDE\nExec="%s" %%F\nIcon=applications-development\nTerminal=false\nCategories=Development;IDE;\n' "$launcher" > "$tmp/theia.desktop" || return 1
  chmod 0644 "$tmp/theia.desktop" || return 1
  # Publicação sem clobber; downloads inválidos nunca chegam ao destino final.
  mv -T --no-clobber -- "$tmp/app" "$dest" || return 1
  [[ ! -e "$tmp/app" ]] || return 1
  (set -o noclobber; cat "$tmp/theia" > "$launcher") || return 1
  chmod 0755 "$launcher" || return 1
  (set -o noclobber; cat "$tmp/theia.desktop" > "$desktop") || return 1
  chmod 0644 "$desktop" || return 1
  info "Eclipse Theia instalado. Abra pelo menu ou $launcher; confira a extensao Java no Open VSX."
)


# Distrobox no HOME: os pacotes nativos podem instalar Podman como dependencia
# (por exemplo Debian/LMDE). Fixamos a revisao oficial e nunca instalamos um motor aqui.
distrobox_installed() {
  local executable
  executable="$(command -v distrobox 2>/dev/null || true)"
  [[ -n "$executable" ]] || executable="$HOME/.local/bin/distrobox"
  [[ -x "$executable" ]] && "$executable" --version >/dev/null 2>&1
}
setup_distrobox() (
  if distrobox_installed; then info "Distrobox ja instalado; preservado."; return 0; fi
  local root="$HOME/.local/opt" bin="$HOME/.local/bin" dest="$HOME/.local/opt/configs-linux-distrobox"
  local work name entry revision=75eb465644f6d7278925c2d17107eea599532026
  local -a links=()
  if command -v distrobox >/dev/null 2>&1 || [[ -e "$dest" || -L "$dest" ]]; then
    warn "Distrobox anterior/incompleto; preservado."; return 1
  fi
  command -v git >/dev/null || { warn "Git indisponivel para Distrobox."; return 1; }
  confirm "Instalar Distrobox oficial no HOME, sem motor de containers?" || return 1
  mkdir -p "$root" "$bin" || return 1
  work="$(mktemp -d "$root/.distrobox.XXXXXX")" || return 1
  trap 'rm -rf -- "$work"' EXIT
  # Clone superficial do tag de release; a revisao deve coincidir com o commit auditado.
  git clone --depth 1 --branch 1.8.2.6 -- https://github.com/89luca89/distrobox.git "$work/source" || return 1
  [[ "$(git -C "$work/source" rev-parse HEAD)" == "$revision" ]] || { warn "Revisao Distrobox inesperada."; return 1; }
  # O install oficial opera offline quando os arquivos da release estao presentes.
  [[ -f "$work/source/distrobox-enter" ]] || return 1
  sh "$work/source/install" --prefix "$work/prefix" || return 1
  [[ -x "$work/prefix/bin/distrobox" && -x "$work/prefix/bin/distrobox-enter" ]] || return 1
  "$work/prefix/bin/distrobox" --version >/dev/null || return 1
  for entry in "$work/prefix/bin"/distrobox*; do
    [[ -f "$entry" && -x "$entry" ]] || return 1
    name="${entry##*/}"
    if [[ -e "$bin/$name" || -L "$bin/$name" ]]; then
      warn "Distrobox: $bin/$name ja existe; preservado."; return 1
    fi
    links+=("$name")
  done
  mv -T --no-clobber -- "$work/prefix" "$dest" || return 1
  [[ ! -e "$work/prefix" ]] || return 1
  # Links locais para todos os comandos oficiais; sem sobrescrever executaveis do usuario.
  local -a created=()
  for name in "${links[@]}"; do
    if ! ln -s -- "$dest/bin/$name" "$bin/$name"; then
      for entry in "${created[@]}"; do
        [[ "$(readlink "$bin/$entry")" == "$dest/bin/$entry" ]] && rm -- "$bin/$entry"
      done
      warn "Links Distrobox incompletos; revise $dest."; return 1
    fi
    created+=("$name")
  done
  distrobox_installed || return 1
  info "Distrobox instalado no HOME. Use Docker (extra --with-docker), sem sudo, quando precisar de containers."
)

# Enumera os pacotes da base Dev e módulos opcionais requisitados pela política atual.
developer_packages() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local extras="${1:-none}"
  printf '%s\n' git curl wget ca-certificates unzip jq python3 gh
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" native-stack; then
    # Seleciona a implementação aplicável ao valor de "${DISTRO_BACKEND:-}"; os demais casos seguem
    # os seus próprios caminhos.
    case "${DISTRO_BACKEND:-}" in
      fedora|dnf|zypper) printf '%s\n' gcc gcc-c++ make ;;
      *) printf '%s\n' build-essential ;;
    esac
    printf '%s\n' openjdk-21-jdk maven pipx
  elif profile_has "$extras" theia; then
    # Somente Java/Maven; não ativa PHP, compiladores ou a stack nativa inteira.
    printf '%s\n' openjdk-21-jdk maven
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" native-stack || profile_has "$extras" ai; then
    printf '%s\n' python3-pip python3-venv
  fi
}
# Prepara ambiente Dev modular, usando a lista de extras como contrato de instalação.
setup_developer() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local extras="${1:-none}"
  info "Preparando ferramentas Developer no $DISTRO_NAME"
  local -a packages
  # Carrega a saída da consulta em array para preservar um item por linha.
  mapfile -t packages < <(developer_packages "$extras")
  package_install_optional "Developer" "${packages[@]}"
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v curl >/dev/null; then
    setup_nvm || die "Falha na configuracao NVM."
    setup_mise || warn "Mise incompleto; consulte --verify-profile."
    # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
    if ! profile_has "$extras" dotnet; then
      setup_dotnet_user || warn "SDK .NET no HOME incompleto; consulte --verify-profile."
    fi
    # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
    if profile_has "$extras" dotnet11; then setup_dotnet_user 11 || warn "SDK .NET 11 incompleto; consulte --verify-profile."; fi
    # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
    if profile_has "$extras" nix; then setup_nix || warn "Nix incompleto; consulte --verify-profile."; fi
  else warn "Curl indisponivel: NVM/Mise/Nix nao instalados."; fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" node; then package_install_optional "Node.js (pacotes da distribuicao)" nodejs npm; fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" docker; then (setup_docker) || warn "Docker incompleto; consulte --verify-profile."; fi
  setup_distrobox || warn "Distrobox incompleto; consulte --verify-profile."
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" virtualbox; then (setup_virtualbox) || warn "VirtualBox incompleto; consulte --verify-profile."; fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" vscode; then (setup_vscode) || warn "VS Code incompleto; consulte --verify-profile."; fi
  if profile_has "$extras" rider; then setup_rider || warn "JetBrains Rider incompleto; consulte --verify-profile."; fi
  if profile_has "$extras" theia; then setup_theia || warn "Eclipse Theia incompleto; consulte --verify-profile."; fi
  info "Ambiente Developer processado (pacotes indisponiveis foram reportados)."
}
