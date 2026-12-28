#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/home/config" XDG_CONFIG_DIRS="$tmp/shared" XDG_STATE_HOME="$tmp/state"
export UNIT_STATE="$tmp/units" CALLS="$tmp/calls"
mkdir -p "$XDG_CONFIG_HOME/autostart" "$XDG_CONFIG_DIRS/autostart" "$tmp/mock"
export PATH="$tmp/mock:$PATH"
cat > "$tmp/mock/systemctl" <<'MOCK'
#!/bin/bash
set -eu
scope=system
if [[ "$1" == --user ]]; then scope=user; shift; fi
action="$1"; unit="$2"
printf '%s %s %s\n' "$scope" "$action" "$unit" >> "$CALLS"
key="$scope:$unit"
case "$action" in
  is-enabled) grep -Fxq "$key" "$UNIT_STATE" && echo enabled || echo disabled ;;
  disable) grep -Fxv "$key" "$UNIT_STATE" > "$UNIT_STATE.tmp" || true; mv "$UNIT_STATE.tmp" "$UNIT_STATE" ;;
  enable) printf '%s\n' "$key" >> "$UNIT_STATE" ;;
  *) exit 99 ;;
esac
MOCK
cat > "$tmp/mock/sudo" <<'MOCK'
#!/bin/bash
set -eu
printf 'sudo %s\n' "$1" >> "$CALLS"
[[ "$1" != -v ]] || exit 0
[[ "$1" == systemctl ]] || exit 99
exec "$@"
MOCK
chmod +x "$tmp/mock/"*
printf '%s\n' system:docker.service system:docker.socket system:containerd.service system:nix-daemon.service system:nix-daemon.socket system:touchegg.service system:NetworkManager.service system:cups.service system:bluetooth.service user:docker-desktop.service > "$UNIT_STATE"
cp "$UNIT_STATE" "$tmp/before-units"
printf '[Desktop Entry]\nName=Linux Hybrid Plank\nExec=plank\nHidden=false\nX-GNOME-Autostart-enabled=true\n' > "$XDG_CONFIG_HOME/autostart/linux-hybrid-plank.desktop"
printf '[Desktop Entry]\nName=Plank\nExec=plank --secret-token-test\n' > "$XDG_CONFIG_HOME/autostart/plank.desktop"
cp "$XDG_CONFIG_HOME/autostart/linux-hybrid-plank.desktop" "$tmp/before-plank"
printf '[Desktop Entry]\nName=CopyQ\nExec=copyq\n' > "$XDG_CONFIG_HOME/autostart/copyq.desktop"
printf '[Desktop Entry]\nName=Touchégg\nExec=touchegg\n' > "$XDG_CONFIG_DIRS/autostart/touchegg.desktop"
printf '[Desktop Entry]\nName=Unknown utility\nExec=other\n' > "$XDG_CONFIG_HOME/autostart/unknown.desktop"
printf '[Desktop Entry]\nName=Claude Desktop\nExec=claude-desktop\n' > "$XDG_CONFIG_DIRS/autostart/vendor-claude.desktop"
printf '[Desktop Entry]\nName=Whatsie\nHidden=true\n' > "$XDG_CONFIG_HOME/autostart/com.ktechpit.whatsie.desktop"
cp -r "$XDG_CONFIG_HOME/autostart" "$tmp/before-dir"
script="$ROOT/scripts/lean-startup.py"
out="$(python3 "$script" plan)"
if grep -q 'linux-hybrid-plank.desktop' <<< "$out"; then echo '[ERRO] Dock gerenciada em plano manual'; exit 1; fi
grep -q 'plank.desktop' <<< "$out"
grep -q 'vendor-claude.desktop' <<< "$out"
grep -q 'containerd.service' <<< "$out"
! grep -q 'secret-token-test' <<< "$out"
! grep -q 'sudo' "$CALLS"
diff -r "$tmp/before-dir" "$XDG_CONFIG_HOME/autostart"
cmp "$UNIT_STATE" "$tmp/before-units"
[[ ! -e "$XDG_STATE_HOME" ]]
# CI is unprivileged. For a root runner test the functions with fake systemctl instead.
run_apply() {
  if [[ "$EUID" == 0 ]]; then
    python3 - "$script" "$@" <<'PY'
import runpy, sys
from pathlib import Path
mod = runpy.run_path(sys.argv[1])
if sys.argv[2] == "apply":
    raise SystemExit(mod["apply"](mod["app_plan"](), mod["unit_plan"]()))
raise SystemExit(mod["restore"](Path(sys.argv[3])))
PY
  else
    python3 "$script" "$@"
  fi
}
out="$(run_apply apply)"
backup="$(sed -n 's/^Backup: //p' <<< "$out")"
[[ -f "$backup" ]]
cmp "$tmp/before-plank" "$XDG_CONFIG_HOME/autostart/linux-hybrid-plank.desktop"
grep -Fxq 'Hidden=true' "$XDG_CONFIG_HOME/autostart/plank.desktop"
grep -Fxq 'Hidden=true' "$XDG_CONFIG_HOME/autostart/vendor-claude.desktop"
cmp "$tmp/before-dir/copyq.desktop" "$XDG_CONFIG_HOME/autostart/copyq.desktop"
cmp "$tmp/before-dir/unknown.desktop" "$XDG_CONFIG_HOME/autostart/unknown.desktop"
cmp "$tmp/before-dir/com.ktechpit.whatsie.desktop" "$XDG_CONFIG_HOME/autostart/com.ktechpit.whatsie.desktop"
[[ ! -e "$XDG_CONFIG_HOME/autostart/touchegg.desktop" ]]
for unit in system:docker.service system:docker.socket system:containerd.service system:nix-daemon.service system:nix-daemon.socket user:docker-desktop.service; do ! grep -Fxq "$unit" "$UNIT_STATE"; done
for unit in system:touchegg.service system:NetworkManager.service system:cups.service system:bluetooth.service; do grep -Fxq "$unit" "$UNIT_STATE"; done
run_apply apply | grep -q 'Nenhuma alteracao necessaria'
run_apply restore "$backup"
diff -r "$tmp/before-dir" "$XDG_CONFIG_HOME/autostart"
diff <(sort "$UNIT_STATE") <(sort "$tmp/before-units")
! grep -E ' (stop|mask|restart|start) ' "$CALLS"
grep -q 'Hidden=false' "$ROOT/scripts/perfis-cinnamon.sh"
echo '[OK] inicio manual: simulacao, exclusoes, system/user, XDG, idempotencia e restauracao'
