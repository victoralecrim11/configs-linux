#!/usr/bin/env bash
# Testa sem sessao grafica real: gsettings fake, estado HOME temporario.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/bin"
export PATH="$tmp/bin:$PATH" XDG_STATE_HOME="$tmp/state" XDG_CURRENT_DESKTOP=Cinnamon XDG_SESSION_TYPE=x11 DISPLAY=:99 DBUS_SESSION_BUS_ADDRESS=unix:path=/mock
export MOCK_STATE="$tmp/gsettings.json"
cat > "$tmp/bin/gsettings" <<'PY'
#!/usr/bin/env python3
import ast, json, os, sys
p = os.environ["MOCK_STATE"]
with open(p) as f: d = json.load(f)
op, schema, key, *values = sys.argv[1:]
assert schema == "org.cinnamon"
if op == "get": print(repr(d[key]))
elif op == "writable": print("true")
elif op == "set":
    assert key == "enabled-applets"
    d[key] = ast.literal_eval(values[0])
    with open(p, "w") as f: json.dump(d, f)
else: sys.exit(1)
PY
chmod +x "$tmp/bin/gsettings"
cat > "$MOCK_STATE" <<'JSON'
{"panels-enabled":["1:0:bottom"],"enabled-applets":["panel1:left:0:menu@cinnamon.org:0","panel1:left:1:panel-launchers@cinnamon.org:2","panel1:left:2:grouped-window-list@cinnamon.org:3","panel1:right:0:systray@cinnamon.org:4","panel1:right:1:calendar@cinnamon.org:5","panel1:left:3:separator@cinnamon.org:6"]}
JSON
cp "$MOCK_STATE" "$tmp/original"
script="$ROOT/scripts/centralizar-barra-cinnamon.sh"
bash "$script" --dry-run
cmp "$MOCK_STATE" "$tmp/original"
test ! -e "$XDG_STATE_HOME"
bash "$script" --apply
python3 - <<'PY'
import json,os
with open(os.environ["MOCK_STATE"]) as f: d=json.load(f)
assert d["panels-enabled"]==["1:0:bottom"]
assert d["enabled-applets"]==[
 "panel1:left:0:separator@cinnamon.org:6",
 "panel1:center:0:menu@cinnamon.org:0",
 "panel1:center:1:panel-launchers@cinnamon.org:2",
 "panel1:center:2:grouped-window-list@cinnamon.org:3",
 "panel1:right:0:systray@cinnamon.org:4",
 "panel1:right:1:calendar@cinnamon.org:5"]
PY
cp "$MOCK_STATE" "$tmp/centered"
bash "$script" --apply
cmp "$MOCK_STATE" "$tmp/centered"
bash "$script" --restore
python3 - "$tmp/original" <<'PY'
import json,os,sys
assert json.load(open(sys.argv[1]))==json.load(open(os.environ["MOCK_STATE"]))
PY
# Multipainel deve ser rejeitado sem tocar na lista existente.
python3 - <<'PY'
import json,os
p=os.environ["MOCK_STATE"]
d=json.load(open(p));d["panels-enabled"].append("2:1:top")
json.dump(d,open(p,"w"))
PY
cp "$MOCK_STATE" "$tmp/multi"
if bash "$script" --apply; then exit 1; fi
cmp "$MOCK_STATE" "$tmp/multi"
echo "Centralizacao Cinnamon: testes OK."
