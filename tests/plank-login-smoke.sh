#!/usr/bin/env bash
# Simulate repeated Cinnamon X11 logins without a display or real Plank process.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_STATE_HOME="$tmp/state" TRACE="$tmp/calls"
mkdir -p "$HOME" "$tmp/bin" "$XDG_STATE_HOME/linux-hybrid-v2/cinnamon"
export PATH="$tmp/bin:$PATH" DISPLAY=:9 XDG_CURRENT_DESKTOP=X-Cinnamon XDG_SESSION_TYPE=x11
cat > "$tmp/bin/plank" <<'MOCK'
#!/bin/bash
printf 'plank-start\n' >> "$TRACE"
touch "$TRACE.running"
MOCK
cat > "$tmp/bin/pgrep" <<'MOCK'
#!/bin/bash
[[ -f "$TRACE.running" ]]
MOCK
cat > "$tmp/bin/gsettings" <<'MOCK'
#!/bin/bash
case "$3" in hide-mode) echo "'intelligent'" ;; theme) echo "'Default'" ;; *) exit 1 ;; esac
MOCK
chmod +x "$tmp/bin/"*
launcher="$XDG_STATE_HOME/linux-hybrid-v2/cinnamon/plank-overlay-x11.sh"
install -m 700 "$ROOT/scripts/plank-overlay-x11.sh" "$launcher"
# Never start Plank in other desktops or Wayland.
XDG_SESSION_TYPE=wayland bash "$launcher" --start
XDG_CURRENT_DESKTOP=XFCE bash "$launcher" --start
env -u XDG_CURRENT_DESKTOP bash "$launcher" --start
env -u DISPLAY bash "$launcher" --start
[[ ! -e "$TRACE" ]]
# First login starts the process, subsequent launch in the same session no-op.
bash "$launcher" --start
bash "$launcher" --start
[[ "$(grep -c '^plank-start$' "$TRACE")" == 1 ]]
[[ -f "$XDG_STATE_HOME/linux-hybrid-v2/cinnamon/plank-login.log" ]]
# Simulate process disappearance on shutdown; new login recreates it.
rm "$TRACE.running"
bash "$launcher" --start
[[ "$(grep -c '^plank-start$' "$TRACE")" == 2 ]]
echo '[OK] Plank login: persistencia, Cinnamon X11 apenas e sem processo duplicado'
