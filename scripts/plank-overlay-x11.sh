#!/usr/bin/env bash
# One-shot X11 overlay for Catppuccin Plank. No daemon or polling after startup.
set -Eeuo pipefail
schema='net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/'
mode="${1:---apply}"
[[ "$mode" == --apply || "$mode" == --start ]] || exit 2
[[ "${XDG_SESSION_TYPE:-}" == x11 ]] || exit 0
if [[ "$mode" == --start ]] && ! pgrep -u "$UID" -x plank >/dev/null; then
  nohup plank >/dev/null 2>&1 </dev/null &
fi
[[ "$(gsettings get "$schema" hide-mode)" == "'none'" ]] || exit 0
[[ "$(gsettings get "$schema" theme)" == "'Linux-Hybrid-Catppuccin"* ]] || exit 0
for cmd in wmctrl xprop; do
  command -v "$cmd" >/dev/null || { echo "Plank overlay: falta $cmd" >&2; exit 1; }
done
for i in {1..30}; do
  mapfile -t ids < <(wmctrl -lx | awk 'tolower($3)=="plank.plank" {print $1}')
  if (( ${#ids[@]} == 1 )) && [[ "${ids[0]}" =~ ^0x[0-9a-fA-F]+$ ]] &&
     xprop -id "${ids[0]}" _NET_WM_WINDOW_TYPE | grep -q '_NET_WM_WINDOW_TYPE_DOCK'; then
    # Wait for the mapped dock to publish its strut, then release it.
    sleep 0.3
    xprop -id "${ids[0]}" -remove _NET_WM_STRUT_PARTIAL -remove _NET_WM_STRUT
    exit 0
  fi
  sleep 0.2
done
echo 'Plank overlay: janela unica da dock nao localizada.' >&2
exit 1
