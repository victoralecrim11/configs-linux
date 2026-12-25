#!/usr/bin/env bash
# Kit Google para Dev/Full; instalacoes no usuario e autenticacao manual.
google_dev_root() { printf '%s\n' "$HOME/.local/opt/configs-linux-google"; }

google_sdk_installed() {
  local root
  root="$(google_dev_root)"
  [[ -x "$root/antigravity-sdk/bin/python" && -x "$root/adk/bin/python" ]] &&
    "$root/antigravity-sdk/bin/python" -m pip show google-antigravity >/dev/null 2>&1 &&
    "$root/adk/bin/python" -m pip show google-adk >/dev/null 2>&1 &&
    "$root/adk/bin/python" -m pip show google-genai >/dev/null 2>&1
}

google_ide_installed() {
  dev_ai_command_exists antigravity-ide || dev_ai_command_exists antigravity
}

google_dev_path() {
  export PATH="$HOME/.local/bin:$PATH"
  local rc
  for rc in "$HOME/.bashrc" "${ZDOTDIR:-$HOME}/.zshrc"; do
    grep -Fqs '# configs-linux-google PATH' "$rc" || \
      printf '\n# configs-linux-google PATH\nexport PATH="$HOME/.local/bin:$PATH"\n' >> "$rc"
  done
  local fish_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d"
  mkdir -p "$fish_dir"
  if [[ ! -e "$fish_dir/configs-linux-google.fish" ]]; then
    printf '%s\n' 'fish_add_path --path "$HOME/.local/bin"' > "$fish_dir/configs-linux-google.fish"
  fi
}

setup_google_agy() (
  export PATH="$HOME/.local/bin:$PATH"
  if dev_ai_command_exists agy; then info "Antigravity CLI ja disponivel."; return 0; fi
  confirm "Instalar Antigravity CLI (agy) pelo instalador oficial Google?" || return 0
  local tmp
  tmp="$(mktemp)"
  trap 'rm -f -- "$tmp"' EXIT
  curl --proto '=https' --tlsv1.2 -fsSL --retry 2 https://antigravity.google/cli/install.sh -o "$tmp" &&
    bash "$tmp" || { warn "Falha ao instalar agy."; return 0; }
  "$HOME/.local/bin/agy" --version || warn "agy nao encontrado apos instalacao."
)

google_ide_url() {
  local arch
  case "$1" in
    x86_64) arch=linux-x64 ;;
    aarch64|arm64) arch=linux-arm ;;
    *) return 1 ;;
  esac
  printf 'https://edgedl.me.gvt1.com/edgedl/release2/j0qc3/antigravity/stable/2.10.0-5643617398816768/%s/Antigravity%%20IDE.tar.gz\n' "$arch"
}

# New tarballs use antigravity-ide as the top-level executable, older
# releases use antigravity. Never mistake the small bin/ CLI shim for the root.
google_ide_binary() {
  local root="$1" bin base
  while IFS= read -r -d '' bin; do
    base="$(dirname "$bin")"
    [[ -f "$base/resources/app/product.json" ]] || continue
    printf '%s\n' "$bin"
    return 0
  done < <(find "$root" -maxdepth 2 -type f \( -name antigravity-ide -o -name antigravity \) -executable -print0)
  return 1
}

setup_google_ide() (
  if google_ide_installed; then info "Antigravity IDE ja disponivel."; return 0; fi
  local url tmp bin dest launcher name cli icon
  url="$(google_ide_url "$(uname -m)")" || { warn "Arquitetura IDE nao suportada."; return 0; }
  dest="$(google_dev_root)/antigravity-ide"
  launcher="$HOME/.local/bin/antigravity-ide"
  if [[ -e "$dest" || -L "$dest" || -e "$launcher" || -L "$launcher" ]]; then
    warn "Destino Antigravity ja existe; preservado. Revise instalacao manualmente."
    return 0
  fi
  confirm "Baixar Antigravity IDE 2.10.0 do site oficial Google?" || return 0
  mkdir -p "$(google_dev_root)" "$HOME/.local/bin" "$HOME/.local/share/applications"
  tmp="$(mktemp -d "$(google_dev_root)/.ide-XXXXXXXX")"
  trap 'rm -rf -- "$tmp"' EXIT
  mkdir "$tmp/extract"
  curl --proto '=https' --tlsv1.2 -fsSL --retry 2 "$url" -o "$tmp/ide.tar.gz" &&
    tar -xzf "$tmp/ide.tar.gz" --no-same-owner -C "$tmp/extract" ||
    { warn "Falha no download/extracao do IDE."; return 0; }
  bin="$(google_ide_binary "$tmp/extract")" || { warn "Binario Antigravity nao encontrado."; return 0; }
  name="${bin##*/}"
  mv -T -- "$(dirname "$bin")" "$dest" || { warn "Falha ao instalar IDE."; return 0; }
  cli="$dest/$name"
  [[ ! -x "$dest/bin/$name" ]] || cli="$dest/bin/$name"
  ln -s -- "$cli" "$launcher" || { warn "Falha ao criar atalho IDE."; return 0; }
  local desktop="$HOME/.local/share/applications/configs-linux-antigravity-ide.desktop"
  if [[ ! -e "$desktop" ]]; then
    printf '[Desktop Entry]\nType=Application\nName=Antigravity IDE\nExec="%s" %%F\nTerminal=false\nCategories=Development;IDE;\n' "$launcher" > "$desktop"
    icon="$dest/resources/app/resources/linux/code.png"
    [[ ! -r "$icon" ]] || printf 'Icon=%s\n' "$icon" >> "$desktop"
    chmod 0644 "$desktop"
  fi
)

setup_google_sdks() {
  if google_sdk_installed; then info "SDKs Google ja disponiveis."; return 0; fi
  confirm "Instalar Antigravity SDK, Google ADK e GenAI SDK em venvs isolados?" || return 0
  local root name
  root="$(google_dev_root)"
  mkdir -p "$root"
  for name in antigravity-sdk adk; do
    if [[ ! -x "$root/$name/bin/python" ]]; then
      if [[ -e "$root/$name" ]]; then warn "Venv $name incompleto; preservado."; continue; fi
      python3 -m venv "$root/$name" || { warn "Falha ao criar venv $name."; continue; }
    fi
    case "$name" in
      antigravity-sdk) "$root/$name/bin/python" -m pip install google-antigravity || warn "Falha no Antigravity SDK." ;;
      adk) "$root/$name/bin/python" -m pip install google-adk google-genai || warn "Falha no ADK/GenAI SDK." ;;
    esac
  done
  google_sdk_installed || warn "SDKs Google incompletos; consulte --verify-profile."
}

setup_google_dev_tools() {
  google_dev_path
  setup_google_agy
  if [[ "${DESKTOP_KIND:-other}" != other ]]; then setup_google_ide; fi
  setup_google_sdks
}
