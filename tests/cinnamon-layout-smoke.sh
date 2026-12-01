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
