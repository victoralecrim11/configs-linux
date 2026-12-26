#!/usr/bin/env bash
# Fixture isolada: nao captura conteudo real, nao abre janelas e nao instala pacotes.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config" XDG_CURRENT_DESKTOP=X-Cinnamon XDG_SESSION_TYPE=x11 DISPLAY=:99 DBUS_SESSION_BUS_ADDRESS=mock COPYQ_STATE="$tmp/server"
mkdir -p "$HOME" "$tmp/bin"
export PATH="$tmp/bin:$PATH"
cat > "$tmp/bin/copyq" <<'MOCK'
#!/usr/bin/env bash
if [[ $# == 0 ]]; then touch "$COPYQ_STATE"; exit 0; fi
[[ "$1" == eval && -f "$COPYQ_STATE" ]] || exit 1
if [[ "$2" == *monitoring* && "${DISABLED:-0}" == 1 ]]; then exit 1; fi
MOCK
cat > "$tmp/bin/pgrep" <<'MOCK'
#!/usr/bin/env bash
[[ "${CONCURRENT:-0}" == 1 ]]
MOCK
chmod +x "$tmp/bin/"*
s="$ROOT/scripts/configurar-copyq-cinnamon.sh"
auto="$XDG_CONFIG_HOME/autostart/copyq.desktop"
bash "$s" --dry-run
if bash "$s" --verify; then exit 1; fi
[[ ! -e "$auto" && ! -e "$COPYQ_STATE" ]]
if XDG_SESSION_TYPE=wayland bash "$s" --apply; then exit 1; fi
if CONCURRENT=1 bash "$s" --apply; then exit 1; fi
[[ ! -e "$auto" && ! -e "$COPYQ_STATE" ]]
bash "$s" --apply
bash "$s" --verify
grep -Fxq 'Exec=copyq' "$auto"
grep -Fxq 'OnlyShowIn=X-Cinnamon;Cinnamon;' "$auto"
cp "$auto" "$tmp/first"
bash "$s" --apply
cmp "$auto" "$tmp/first"
# Existing disabled/modified autostart and disabled monitoring are preserved.
printf '\nHidden=true\n' >> "$auto"
cp "$auto" "$tmp/disabled"
if bash "$s" --apply; then exit 1; fi
if bash "$s" --verify; then exit 1; fi
cmp "$auto" "$tmp/disabled"
cp "$tmp/first" "$auto"
if DISABLED=1 bash "$s" --apply; then exit 1; fi
if DISABLED=1 bash "$s" --verify; then exit 1; fi
cmp "$auto" "$tmp/first"
echo '[OK] CopyQ: autostart, servidor, monitoramento, conflitos, idempotencia e privacidade'
