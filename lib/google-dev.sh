#!/usr/bin/env bash
# Prepara agy, IDE Antigravity e SDKs Google isolados, sem autenticar ou ativar serviços.
# Kit Google para Dev/Full; instalacoes no usuario e autenticacao manual.
# Resolve o diretório local de ferramentas Google para o usuário.
google_dev_root() { printf '%s\n' "$HOME/.local/opt/configs-linux-google"; }

# Confere os SDKs Google esperados nos ambientes Python isolados.
google_sdk_installed() {
  local root
  root="$(google_dev_root)"
  [[ -x "$root/antigravity-sdk/bin/python" && -x "$root/adk/bin/python" ]] &&
    "$root/antigravity-sdk/bin/python" -m pip show google-antigravity >/dev/null 2>&1 &&
    "$root/adk/bin/python" -m pip show google-adk >/dev/null 2>&1 &&
    "$root/adk/bin/python" -m pip show google-genai >/dev/null 2>&1
}

# Localiza a IDE Antigravity já instalada.
google_ide_installed() {
  dev_ai_command_exists antigravity-ide || dev_ai_command_exists antigravity
}

# Resolve o caminho da ferramenta Google no ambiente do usuário.
google_dev_path() {
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export PATH="$HOME/.local/bin:$PATH"
  local rc
  # Percorre os itens disponíveis, usando rc como o elemento corrente de cada iteração.
  for rc in "$HOME/.bashrc" "${ZDOTDIR:-$HOME}/.zshrc"; do
    grep -Fqs '# configs-linux-google PATH' "$rc" || \
      printf '\n# configs-linux-google PATH\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$rc"
  done
  local fish_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d"
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p "$fish_dir"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -e "$fish_dir/configs-linux-google.fish" ]]; then
    printf '%s\n' 'fish_add_path --path "$HOME/.local/bin"' > "$fish_dir/configs-linux-google.fish"
  fi
}

# Instala ou reaproveita a CLI agy.
setup_google_agy() (
  # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
  export PATH="$HOME/.local/bin:$PATH"
  if dev_ai_command_exists agy; then info "Antigravity CLI ja disponivel."; return 0; fi
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Instalar Antigravity CLI (agy) pelo instalador oficial Google?" || return 0
  local tmp
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  tmp="$(mktemp)"
  # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
  trap 'rm -f -- "$tmp"' EXIT
  # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
  curl --proto '=https' --tlsv1.2 -fsSL --retry 2 https://antigravity.google/cli/install.sh -o "$tmp" &&
    bash "$tmp" || { warn "Falha ao instalar agy."; return 0; }
  "$HOME/.local/bin/agy" --version || warn "agy nao encontrado apos instalacao."
)

# Seleciona a URL do artefato IDE pela arquitetura suportada.
google_ide_url() {
  local arch
  # Seleciona a implementação aplicável ao valor de "$1"; os demais casos seguem os seus próprios
  # caminhos.
  case "$1" in
    x86_64) arch=linux-x64 ;;
    aarch64|arm64) arch=linux-arm ;;
    *) return 1 ;;
  esac
  printf 'https://edgedl.me.gvt1.com/edgedl/release2/j0qc3/antigravity/stable/2.10.0-5643617398816768/%s/Antigravity%%20IDE.tar.gz\n' "$arch"
}

# New tarballs use antigravity-ide as the top-level executable, older
# releases use antigravity. Never mistake the small bin/ CLI shim for the root.
# Localiza o executável da IDE na instalação gerenciada.
google_ide_binary() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local root="$1" bin base
  # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
  while IFS= read -r -d '' bin; do
    base="$(dirname "$bin")"
    [[ -f "$base/resources/app/product.json" ]] || continue
    printf '%s\n' "$bin"
    return 0
  done < <(find "$root" -maxdepth 2 -type f \( -name antigravity-ide -o -name antigravity \) -executable -print0)
  return 1
}

# Prepara Antigravity no HOME e seu lançamento sem modificar projetos.
setup_google_ide() (
  if google_ide_installed; then info "Antigravity IDE ja disponivel."; return 0; fi
  local url tmp bin dest launcher name cli icon
  url="$(google_ide_url "$(uname -m)")" || { warn "Arquitetura IDE nao suportada."; return 0; }
  dest="$(google_dev_root)/antigravity-ide"
  launcher="$HOME/.local/bin/antigravity-ide"
  # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
  if [[ -e "$dest" || -L "$dest" || -e "$launcher" || -L "$launcher" ]]; then
    warn "Destino Antigravity ja existe; preservado. Revise instalacao manualmente."
    return 0
  fi
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Baixar Antigravity IDE 2.10.0 do site oficial Google?" || return 0
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p "$(google_dev_root)" "$HOME/.local/bin" "$HOME/.local/share/applications"
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  tmp="$(mktemp -d "$(google_dev_root)/.ide-XXXXXXXX")"
  # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
  trap 'rm -rf -- "$tmp"' EXIT
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir "$tmp/extract"
  # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
  curl --proto '=https' --tlsv1.2 -fsSL --retry 2 "$url" -o "$tmp/ide.tar.gz" &&
    tar -xzf "$tmp/ide.tar.gz" --no-same-owner -C "$tmp/extract" ||
    { warn "Falha no download/extracao do IDE."; return 0; }
  bin="$(google_ide_binary "$tmp/extract")" || { warn "Binario Antigravity nao encontrado."; return 0; }
  name="${bin##*/}"
  # Move ou substitui o recurso no destino definido depois das verificações anteriores.
  mv -T -- "$(dirname "$bin")" "$dest" || { warn "Falha ao instalar IDE."; return 0; }
  cli="$dest/$name"
  [[ ! -x "$dest/bin/$name" ]] || cli="$dest/bin/$name"
  # Cria o link para o executável/recurso selecionado; não altere o destino sem considerar
  # instalações existentes.
  ln -s -- "$cli" "$launcher" || { warn "Falha ao criar atalho IDE."; return 0; }
  local desktop="$HOME/.local/share/applications/configs-linux-antigravity-ide.desktop"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -e "$desktop" ]]; then
    printf '[Desktop Entry]\nType=Application\nName=Antigravity IDE\nExec="%s" %%F\nTerminal=false\nCategories=Development;IDE;\n' "$launcher" > "$desktop"
    icon="$dest/resources/app/resources/linux/code.png"
    [[ ! -r "$icon" ]] || printf 'Icon=%s\n' "$icon" >> "$desktop"
    # Define as permissões/identidade do recurso conforme a finalidade da etapa.
    chmod 0644 "$desktop"
  fi
)

# Instala bibliotecas Google em ambientes virtuais Python dedicados.
setup_google_sdks() {
  if google_sdk_installed; then info "SDKs Google ja disponiveis."; return 0; fi
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Instalar Antigravity SDK, Google ADK e GenAI SDK em venvs isolados?" || return 0
  local root name
  root="$(google_dev_root)"
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p "$root"
  # Percorre os itens disponíveis, usando name como o elemento corrente de cada iteração.
  for name in antigravity-sdk adk; do
    if [[ ! -x "$root/$name/bin/python" ]]; then
      # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
      if [[ -e "$root/$name" ]]; then warn "Venv $name incompleto; preservado."; continue; fi
      python3 -m venv "$root/$name" || { warn "Falha ao criar venv $name."; continue; }
    fi
    # Seleciona a implementação aplicável ao valor de "$name"; os demais casos seguem os seus
    # próprios caminhos.
    case "$name" in
      antigravity-sdk) "$root/$name/bin/python" -m pip install google-antigravity || warn "Falha no Antigravity SDK." ;;
      adk) "$root/$name/bin/python" -m pip install google-adk google-genai || warn "Falha no ADK/GenAI SDK." ;;
    esac
  done
  google_sdk_installed || warn "SDKs Google incompletos; consulte --verify-profile."
}

# Encadeia CLI, IDE e SDKs do kit Google.
setup_google_dev_tools() {
  google_dev_path
  setup_google_agy
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "${DESKTOP_KIND:-other}" != other ]]; then setup_google_ide; fi
  setup_google_sdks
}
