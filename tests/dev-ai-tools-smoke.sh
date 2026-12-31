#!/usr/bin/env bash
# Testes com comandos simulados. Nenhuma rede ou instalacao real.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT_ROOT="$ROOT"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home" NVM_DIR="$TMP/nvm" PATH="$TMP/bin:/usr/bin:/bin" TEST_LOG="$TMP/log"
export XDG_DATA_HOME="$HOME/.local/share"
mkdir -p "$HOME" "$NVM_DIR/bin" "$TMP/bin"
: > "$TEST_LOG"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/pacman.sh"
source "$ROOT/lib/flatpak-discover.sh"
source "$ROOT/lib/dev-ai-tools.sh"
cat > "$NVM_DIR/nvm.sh" <<'SH'
nvm() { export PATH="$NVM_DIR/bin:$PATH"; }
SH
cat > "$TMP/bin/npm" <<'SH'
#!/usr/bin/env bash
if [[ "$1" == prefix && "$2" == -g ]]; then echo "$NVM_DIR"; exit 0; fi
printf 'npm %s\n' "$*" >> "$TEST_LOG"
if [[ "$1" == view ]]; then echo 1.2.3; exit 0; fi
if [[ "$1" == uninstall ]]; then
  rm -f "$NVM_DIR/bin/openclaude"
  rm -rf "$NVM_DIR/lib/node_modules/$3"
  exit 0
fi
case "$3" in
  @openai/codex) name=codex ;;
  @twigpine/openclaude@latest|@gitlawb/openclaude@*) name=openclaude ;;
  opencode-ai) name=opencode ;;
  @google/gemini-cli) name=gemini ;;
  @wonderwhy-er/desktop-commander) name=desktop-commander ;;
  *) exit 1 ;;
esac
printf '#!/usr/bin/env bash\nprintf "exec %%s\\n" "$*" >> "$TEST_LOG"\nexit 0\n' > "$NVM_DIR/bin/$name"
chmod +x "$NVM_DIR/bin/$name"
SH
cat > "$TMP/bin/flatpak" <<'SH'
#!/usr/bin/env bash
case "$1" in
  info) [[ -f "$HOME/obsidian" ]] ;;
  remotes) echo flathub ;;
  install) printf 'flatpak %s\n' "$*" >> "$TEST_LOG"; touch "$HOME/obsidian" ;;
  *) exit 1 ;;
esac
SH
cat > "$TMP/bin/curl" <<'SH'
#!/usr/bin/env bash
while (($#)); do
  if [[ "$1" == -o ]]; then
    if [[ "$2" == *.deb ]]; then touch "$2"; else
      printf '#!/usr/bin/env bash\nmkdir -p "$HOME/.local/bin"\nprintf "#!/usr/bin/env bash\\nexit 0\\n" > "$HOME/.local/bin/claude"\nchmod +x "$HOME/.local/bin/claude"\n' > "$2"
    fi
    exit 0
  fi
  shift
done
exit 1
SH
cat > "$TMP/bin/dpkg-deb" <<'SH'
#!/usr/bin/env bash
case "$3" in Package) echo chatgpt ;; Architecture) echo amd64 ;; *) exit 1 ;; esac
SH
cat > "$TMP/bin/apt-get" <<'SH'
#!/usr/bin/env bash
printf 'apt-get %s\n' "$*" >> "$TEST_LOG"
echo '0 upgraded, 1 newly installed, 0 to remove'
SH
cat > "$TMP/bin/sudo" <<'SH'
#!/usr/bin/env bash
[[ "$1" == apt-get ]] || exit 1
shift
apt-get "$@"
printf '#!/usr/bin/env bash\nexit 0\n' > "$(dirname "$TEST_LOG")/bin/chatgpt"
chmod +x "$(dirname "$TEST_LOG")/bin/chatgpt"
SH
cat > "$TMP/bin/uname" <<'SH'
#!/usr/bin/env bash
echo x86_64
SH
cat > "$TMP/bin/node" <<'SH'
#!/usr/bin/env bash
[[ "$1" == -e && "${TEST_OLD_NODE:-0}" == 1 ]] && exit 1
exit 0
SH
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/claude-desktop"
chmod +x "$TMP/bin/"*
eval "$(declare -f dev_ai_command_exists | sed '1s/dev_ai_command_exists/dev_ai_command_exists_original/')"
dev_ai_command_exists() {
  if [[ "$1" == chatgpt ]]; then [[ -x "$TMP/bin/chatgpt" ]]; else dev_ai_command_exists_original "$@"; fi
}
# A transient npx binary must not satisfy the global installation.
printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/desktop-commander"; chmod +x "$TMP/bin/desktop-commander"
DISTRO_BACKEND=debian
DISTRO_VERSION=13
DESKTOP_KIND=kde
setup_dev_ai_tools
setup_dev_ai_tools
[[ "$(grep -c '^npm ' "$TEST_LOG")" == 5 ]]
[[ "$(grep -c '^flatpak install ' "$TEST_LOG")" == 1 ]]
[[ "$(grep -c '^apt-get install ' "$TEST_LOG")" == 1 ]]
for tool in claude codex openclaude opencode gemini chatgpt desktop-commander; do dev_ai_command_exists "$tool"; done
claude_desktop_installed
desktop_commander_installed
[[ -f "$HOME/.local/share/applications/linux-hybrid-desktop-commander.desktop" ]]
[[ "$(grep -c '^exec ' "$TEST_LOG" || true)" == 0 ]] # Never started/paird during setup.
"$HOME/.local/bin/desktop-commander-remote" --help
"$HOME/.local/bin/desktop-commander-local" --no-onboarding
grep -Fxq 'exec remote --help' "$TEST_LOG"
grep -Fxq 'exec --no-onboarding' "$TEST_LOG"
if (TEST_OLD_NODE=1 setup_desktop_commander) >/dev/null 2>&1; then
  echo "[ERRO] Node antigo aceito." >&2; exit 1
fi
# User-modified launcher is not overwritten.
printf 'local customizado\n' > "$HOME/.local/bin/desktop-commander-local"
if setup_desktop_commander >/dev/null 2>&1; then exit 1; fi
grep -Fxq 'local customizado' "$HOME/.local/bin/desktop-commander-local"
cp "$ROOT/scripts/desktop-commander-launcher.sh" "$HOME/.local/bin/desktop-commander-local"

# Uma simulacao com remocao deve bloquear a instalacao real.
rm -- "$TMP/bin/chatgpt"
printf '#!/usr/bin/env bash\necho "Remv exemplo"\n' > "$TMP/bin/apt-get"
: > "$TEST_LOG"
if (setup_chatgpt_desktop) >/dev/null 2>&1; then
  echo '[ERRO] Simulacao com remocao aceita.' >&2
  exit 1
fi
[[ ! -s "$TEST_LOG" ]]
echo '[OK] ferramentas IA: instalacao simulada, idempotencia e bloqueio APT'

# Known official fingerprint; reject altered and additional primary keys.
(
  gpg() {
    printf 'pub:::::::::\nfpr:::::::::%s:\n' "${TEST_KEY:-31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE}"
    if [[ "${TEST_EXTRA_KEY:-0}" == 1 ]]; then printf 'pub:::::::::\nfpr:::::::::EXTRA:\n'; fi
    return 0
  }
  claude_desktop_key_valid ignored
  if TEST_KEY=BAD claude_desktop_key_valid ignored; then exit 1; fi
  if TEST_EXTRA_KEY=1 claude_desktop_key_valid ignored; then exit 1; fi
)
# Simulate official repo creation and install without touching system paths.
(
  rm "$TMP/bin/claude-desktop"
  : > "$TEST_LOG"
  DISTRO_BACKEND=mint; DISTRO_VERSION=27
  dpkg() { if [[ "$1" == --print-architecture ]]; then echo amd64; else return 0; fi; }
  grep() { if [[ "$1" == -Rqs ]]; then return 1; else command grep "$@"; fi; }
  confirm() { printf 'confirm %s\n' "$*" >> "$TEST_LOG"; }
  gpg() { printf 'pub:::::::::\nfpr:::::::::%s:\n' "${TEST_KEY:-31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE}"; }
  sudo() {
    [[ "$1" == install ]] || return 1
    printf 'sudo %s\n' "$*" >> "$TEST_LOG"
    if [[ "${@: -1}" == *.list ]]; then cat "${@: -2:1}" >> "$TEST_LOG"; fi
  }
  package_install_safe() {
    printf 'package %s\n' "$*" >> "$TEST_LOG"
    if [[ "${@: -1}" == claude-desktop ]]; then
      printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/claude-desktop"
      chmod +x "$TMP/bin/claude-desktop"
    fi
  }
  if TEST_KEY=BAD setup_claude_desktop_apt >/dev/null 2>&1; then exit 1; fi
  ! grep -q '^sudo install ' "$TEST_LOG"
  setup_claude_desktop_apt
  grep -Fq 'Mint/LMDE sao derivados' "$TEST_LOG"
  grep -Fq 'https://downloads.claude.ai/claude-desktop/apt/stable stable main' "$TEST_LOG"
  claude_desktop_installed
  count="$(grep -c '^sudo install ' "$TEST_LOG")"
  setup_claude_desktop
  [[ "$(grep -c '^sudo install ' "$TEST_LOG")" == "$count" ]]
)
# Native packages on non-APT systems, AUR only after existing confirmation workflow.
(
  rm -f "$TMP/bin/claude-desktop"
  DISTRO_BACKEND=cachyos
  package_pick() { return 1; }
  aur_install_confirmed() {
    [[ "$1" == claude-desktop ]] || return 1
    printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/bin/claude-desktop"
    chmod +x "$TMP/bin/claude-desktop"
  }
  setup_claude_desktop
  claude_desktop_installed
  rm "$TMP/bin/claude-desktop"
  DISTRO_BACKEND=fedora
  if setup_claude_desktop >/dev/null 2>&1; then exit 1; fi
)
echo '[OK] Claude Desktop: assinatura, repositorio oficial, derivada Mint, idempotencia, AUR e RPM sem fontes'

# Migração npm: não remove o pacote antigo com Node incompatível, não usa --force.
mkdir -p "$NVM_DIR/lib/node_modules/@gitlawb/openclaude" "$HOME/.openclaude"
printf '{"version":"1.2.3"}\n' > "$NVM_DIR/lib/node_modules/@gitlawb/openclaude/package.json"
printf 'keep\n' > "$HOME/.openclaude/session"
confirm(){ return 0; }
: > "$TEST_LOG"
if TEST_OLD_NODE=1 setup_npm_ai_tools; then exit 1; fi
[[ -f "$NVM_DIR/lib/node_modules/@gitlawb/openclaude/package.json" ]]
if grep -q 'npm uninstall' "$TEST_LOG"; then exit 1; fi
setup_npm_ai_tools
grep -Fxq 'npm uninstall -g @gitlawb/openclaude' "$TEST_LOG"
grep -Fxq 'npm install -g @twigpine/openclaude@latest' "$TEST_LOG"
[[ ! -f "$NVM_DIR/lib/node_modules/@gitlawb/openclaude/package.json" ]]
grep -qx keep "$HOME/.openclaude/session"
echo '[OK] OpenClaude: migração de escopo, Node compatível e sessões preservadas'

# Selecao individual nao migra OpenClaude nem instala as outras CLIs.
rm -f "$NVM_DIR/bin/codex" "$NVM_DIR/bin/opencode" "$NVM_DIR/bin/gemini"
: > "$TEST_LOG"
setup_npm_ai_tools codex
[[ -x "$NVM_DIR/bin/codex" && ! -e "$NVM_DIR/bin/opencode" && ! -e "$NVM_DIR/bin/gemini" ]]
[[ "$(cat "$TEST_LOG")" == 'npm install -g @openai/codex' ]]
echo '[OK] npm AI: somente CLI selecionada'
