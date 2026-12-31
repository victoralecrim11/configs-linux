#!/usr/bin/env bash
# Teste local offline com backend Cinnamon simulado.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/bin"
export PATH="$tmp/bin:$PATH" XDG_DATA_HOME="$tmp/data" XDG_STATE_HOME="$tmp/state" XDG_CURRENT_DESKTOP=Cinnamon XDG_SESSION_TYPE=x11 DISPLAY=:99 DBUS_SESSION_BUS_ADDRESS=unix:path=/mock
export MOCK_BG="$tmp/bg"
printf "'file:///old.jpg'\n" > "$MOCK_BG"
cat > "$tmp/bin/gsettings" <<'SH'
#!/usr/bin/env bash
case "$1" in
  list-keys) exit 0 ;;
  writable) echo true ;;
  get) cat "$MOCK_BG" ;;
  set) if [[ "$3" == picture-uri ]]; then printf "'%s'\n" "$4" > "$MOCK_BG"; fi ;;
  *) exit 1 ;;
esac
SH
cat > "$tmp/bin/dconf" <<'SH'
#!/usr/bin/env bash
case "$1" in
  dump) cat "$MOCK_BG" ;;
  reset) : > "$MOCK_BG" ;;
  load) cat > "$MOCK_BG" ;;
  *) exit 1 ;;
esac
SH
chmod +x "$tmp/bin/"*
script="$ROOT/scripts/wallpaper-dev.sh"
bash "$script" --dry-run
test ! -e "$XDG_STATE_HOME" && test ! -e "$XDG_DATA_HOME"
bash "$script" --apply
cmp "$ROOT/assets/dev-fullstack-wallpaper.png" "$XDG_DATA_HOME/backgrounds/configs-linux/dev-fullstack-wallpaper.png"
grep -F "file://$XDG_DATA_HOME/backgrounds/configs-linux/dev-fullstack-wallpaper.png" "$MOCK_BG"
bash "$script" --apply
bash "$script" --restore
grep -Fx "'file:///old.jpg'" "$MOCK_BG"
# Fora de sessao grafica nao deve copiar o recurso.
if XDG_DATA_HOME="$tmp/headless" DBUS_SESSION_BUS_ADDRESS= bash "$script" --apply; then exit 1; fi
test ! -e "$tmp/headless"
echo "Wallpaper Dev: testes OK."
