#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
export PANEL_FIXTURE="$TMP/panel.json"
cat > "$PANEL_FIXTURE" <<'JSON'
{"panels-enabled":["1:0:bottom"],"panels-autohide":["1:false"],"panels-height":["1:40"],"enabled-applets":["panel1:right:0:calendar@cinnamon.org:2","panel1:left:0:menu@cinnamon.org:1"]}
JSON
cat > "$TMP/bin/gsettings" <<'PY'
#!/usr/bin/env python3
import ast,json,os,sys
p=os.environ["PANEL_FIXTURE"]
with open(p) as f: d=json.load(f)
if sys.argv[1]=="get": print(repr(d[sys.argv[3]]))
elif sys.argv[1]=="set":
    d[sys.argv[3]]=ast.literal_eval(sys.argv[4])
    with open(p,"w") as f: json.dump(d,f)
else: raise SystemExit(1)
PY
chmod +x "$TMP/bin/gsettings"
export PATH="$TMP/bin:$PATH"
source "$ROOT/lib/cinnamon-panel.sh"
cinnamon_panel_for_dock on 1
python3 - "$PANEL_FIXTURE" <<'PY'
import json,sys
with open(sys.argv[1]) as f: d=json.load(f)
assert d["panels-enabled"] == ["1:0:top"]
assert d["panels-autohide"] == ["1:true"]
assert d["panels-height"] == ["1:28"]
assert "panel1:center:0:calendar@cinnamon.org:2" in d["enabled-applets"]
assert "panel1:left:0:menu@cinnamon.org:1" in d["enabled-applets"]
PY
cinnamon_panel_for_dock off
python3 - "$PANEL_FIXTURE" <<'PY'
import json,sys
with open(sys.argv[1]) as f: d=json.load(f)
assert d["panels-enabled"] == ["1:0:bottom"]
assert d["panels-autohide"] == ["1:false"]
PY
out="$(bash "$ROOT/scripts/atalhos-windows-cinnamon.sh" --dry-run)"
for binding in '<Super>e' '<Super>l' '<Super>Tab' '<Super><Shift>s' '<Control><Shift>Escape'; do
  grep -Fq "$binding" <<< "$out"
done
python3 - "$ROOT/assets/cinnamon-catppuccin-skyline.svg" <<'PY'
import xml.etree.ElementTree as ET,sys
ET.parse(sys.argv[1])
PY
grep -q '^FillStartColor=49;;50;;68;;210$' "$ROOT/assets/plank-catppuccin/dock.theme"
echo "[OK] Cinnamon: painel auto-oculto, retorno visivel, relogio central, atalhos dry-run e recursos Catppuccin"

# Exercise real dock functions in an isolated HOME; no Plank/X11 process.
(
  export HOME="$TMP/dock-home"
  export XDG_DATA_HOME="$HOME/data"
  state="$HOME/state"
  auto="$HOME/autostart/plank.desktop"
  dock_schema=mock.plank
  mkdir -p "$state" "$XDG_DATA_HOME/plank/themes/Linux-Hybrid-Catppuccin"
  old="$XDG_DATA_HOME/plank/themes/Linux-Hybrid-Catppuccin/dock.theme"
  printf 'FadeOpacity=0.7\n' > "$old"
  log="$state/calls"
  : > "$log"
  touch "$state/running"
  # Load just the dock functions, avoiding the CLI/session check.
  source <(sed -n '/^dock_on() {/,/^dock_off() {/p' "$ROOT/scripts/perfis-cinnamon.sh")
  require_cmd() { :; }
  info() { :; }
  die() { echo "$*" >&2; exit 1; }
  xrandr() { printf 'Virtual-1 connected primary 1280x800+0+0\n'; }
  gsettings() {
    case "$1" in
      range) printf "enum\n'none'\n'intelligent'\n'auto'\n";;
      set) printf '%s %s\n' "$3" "$4" >> "$log";;
      get) printf "'Linux-Hybrid-Catppuccin'\n";;
      reset) printf 'reset %s\n' "$3" >> "$log";;
      *) return 1;;
    esac
  }
  pgrep() { [[ -f "$state/running" ]]; }
  pkill() { printf 'stop\n' >> "$log"; rm -f "$state/running"; }
  nohup() { printf 'start\n' >> "$log"; touch "$state/running"; }
  dock_on cinnamon-catppuccin
  grep -qx 'hide-mode auto' "$log"
  grep -qx 'pressure-reveal false' "$log"
  grep -qx 'zoom-enabled true' "$log"
  grep -qx 'zoom-percent 150' "$log"
  theme="$(sed -n 's/^theme //p' "$log")"
  [[ "$theme" == Linux-Hybrid-Catppuccin-* ]]
  grep -qx 'FadeOpacity=1' "$XDG_DATA_HOME/plank/themes/$theme/dock.theme"
  grep -qx 'FadeOpacity=0.7' "$old"
  ! grep -qx start "$log"
  dock_restart_catppuccin
  [[ "$(tail -n 2 "$log")" == $'stop\nstart' ]]
  : > "$log"
  dock_on cinnamon-macos
  grep -qx 'hide-mode intelligent' "$log"
  grep -qx 'reset theme' "$log"
)
echo '[OK] Catppuccin Plank: actualizacao do tema, zoom, auto-hide e reinicio isolado'
