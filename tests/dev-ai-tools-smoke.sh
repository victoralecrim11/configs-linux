#!/usr/bin/env bash
# Testes com comandos simulados. Nenhuma rede ou instalacao real.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home" NVM_DIR="$TMP/nvm" PATH="$TMP/bin:/usr/bin:/bin" TEST_LOG="$TMP/log"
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
printf 'npm %s\n' "$*" >> "$TEST_LOG"
case "$3" in
  @openai/codex) name=codex ;;
  @gitlawb/openclaude) name=openclaude ;;
  *) exit 1 ;;
esac
printf '#!/usr/bin/env bash\nexit 0\n' > "$NVM_DIR/bin/$name"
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
chmod +x "$TMP/bin/"*
DISTRO_BACKEND=debian
DESKTOP_KIND=kde
setup_dev_ai_tools
setup_dev_ai_tools
[[ "$(grep -c '^npm ' "$TEST_LOG")" == 2 ]]
[[ "$(grep -c '^flatpak install ' "$TEST_LOG")" == 1 ]]
[[ "$(grep -c '^apt-get install ' "$TEST_LOG")" == 1 ]]
for tool in claude codex openclaude chatgpt; do dev_ai_command_exists "$tool"; done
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
