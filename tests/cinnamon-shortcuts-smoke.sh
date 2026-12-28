#!/usr/bin/env bash
# Mock the real GSettings CLI and verify migration, no duplicate bindings,
# preservation of third-party shortcuts, and read-only audit.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Exercise the common desktop entry point, independent of the host's packages
# and without installing or configuring anything on the real system.
(
  PROJECT_ROOT="$ROOT" DESKTOP_KIND=cinnamon
  source "$ROOT/lib/common-desktop.sh"
source "$ROOT/lib/profile-policy.sh"
  events=() dconf_installed=0 monitor_installed=0 clipboard_installed=0
  XDG_SESSION_TYPE=x11
  cinnamon_session_ok() { return 0; }
  setup_flatpak_discover() { :; }
  setup_whatsie() { :; }
  info() { :; }
  warn() { printf '%s\n' "$*" >&2; return 1; }
  command() {
    if [[ "$1" == -v ]]; then
      case "$2" in
        dconf) (( dconf_installed )); return ;;
        gnome-system-monitor) (( monitor_installed )); return ;;
        copyq) (( clipboard_installed )); return ;;
        mate-system-monitor|xfce4-taskmanager|fc-cache) return 1 ;;
      esac
    fi
    builtin command "$@"
  }
  package_install_optional() {
    case "$2" in
      dconf-cli) events+=(backup); dconf_installed=1 ;;
      gnome-system-monitor) events+=(monitor); monitor_installed=1 ;;
      copyq) events+=(clipboard); clipboard_installed=1 ;;
    esac
  }
  gsettings() { :; }
  bash() { if [[ "$1" == "$ROOT/scripts/botoes-cinnamon.sh" && "$2" == --apply ]]; then events+=(buttons); return 0; fi; [[ "$1" == "$ROOT/scripts/atalhos-windows-cinnamon.sh" && "$2" == --apply && "$dconf_installed" == 1 && "$monitor_installed" == 1 && "$clipboard_installed" == 1 ]] || return 1; events+=(apply); }
  setup_common_desktop
  [[ "${events[*]}" == 'backup monitor clipboard buttons apply' ]]
  events=()
  setup_common_desktop
  [[ "${events[*]}" == "buttons apply" ]]
)
echo '[OK] Cinnamon: dependencias de backup e monitor antes da aplicacao; instalados preservados'
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config" XDG_STATE_HOME="$tmp/state" XDG_CURRENT_DESKTOP=X-Cinnamon XDG_SESSION_TYPE=x11 DISPLAY=:99 DBUS_SESSION_BUS_ADDRESS=mock SHORTCUT_STATE="$tmp/state.json"
mkdir -p "$HOME" "$tmp/bin"
export PATH="$tmp/bin:$PATH"
cat > "$tmp/bin/gsettings" <<'PY'
#!/usr/bin/env python3
import ast,json,os,sys
p=os.environ["SHORTCUT_STATE"]; d=json.load(open(p)); op,s,*args=sys.argv[1:]
if op=="list-keys": print("\n".join(d[s])); sys.exit(0)
if op=="writable": print("true"); sys.exit(0)
if s not in d: d[s]={"binding":[],"command":"","name":""}
if op=="get": print(repr(d[s][args[0]]))
elif op=="set":
    d[s][args[0]]=ast.literal_eval(args[1]); json.dump(d,open(p,"w"),sort_keys=True)
else: sys.exit(1)
PY
cat > "$tmp/bin/dconf" <<'MOCK'
#!/usr/bin/env bash
printf '[/]\n'
MOCK
for app in cinnamon-settings cinnamon-screenshot gnome-system-monitor copyq; do
  printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/bin/$app"
done
chmod +x "$tmp/bin/"*
python3 - <<'PY'
import os,json
b="org.cinnamon.desktop.keybindings"
def custom(i): return b+".custom-keybinding:/org/cinnamon/desktop/keybindings/custom-keybindings/"+i+"/"
d={b:{"custom-list":["custom9"],"looking-glass-keybinding":["<Super>l"]},
   b+".wm":{k:[] for k in ("show-desktop","panel-run-dialog","toggle-window-selection","push-tile-left","push-tile-right","maximize","minimize","switch-windows","close","switch-to-workspace-left","switch-to-workspace-right","push-tile-up","push-tile-down")},
   b+".media-keys":{"home":["<Super>e"],"screensaver":[],"terminal":["<Primary><Alt>t"],"area-screenshot-clip":["<Control><Shift>Print","<Super><Shift>s"]},
   custom("custom9"):{"name":"Usuario","command":"meu-app","binding":["<Super>x"]},
   custom("custom0"):{"name":"Orfao","command":"antigo","binding":["<Super>b"]}}
d[b+".wm"]["push-tile-up"]=["<Super>Up"]
d[b+".wm"]["push-tile-down"]=["<Super>Down"]
json.dump(d,open(os.environ["SHORTCUT_STATE"],"w"),sort_keys=True)
PY
s="$ROOT/scripts/atalhos-windows-cinnamon.sh"
mkdir -p "$tmp/no-dconf"
if PATH="$tmp/no-dconf" /bin/bash "$s" --verify; then echo "Toolkit de backup ausente foi aceito"; exit 1; fi
if bash "$s" --verify; then echo "Inventario incompleto foi aceito"; exit 1; fi
bash "$s" --apply
bash "$s" --verify
cp "$SHORTCUT_STATE" "$tmp/first.json"
bash "$s" --apply
cmp "$SHORTCUT_STATE" "$tmp/first.json"
bash "$s" --verify
cmp "$SHORTCUT_STATE" "$tmp/first.json"
python3 - <<'PY'
import json,os
p=os.environ["SHORTCUT_STATE"]; d=json.load(open(p)); b="org.cinnamon.desktop.keybindings"
def custom(i): return b+".custom-keybinding:/org/cinnamon/desktop/keybindings/custom-keybindings/"+i+"/"
assert d[b+".media-keys"]["area-screenshot-clip"]==["<Control><Shift>Print"]
assert d[b+".media-keys"]["terminal"]==["<Primary><Alt>t"]
assert d[custom("custom9")]["binding"]==["<Super>x"]
a={d[custom(i)]["command"]:d[custom(i)] for i in d[b]["custom-list"]}
assert a["cinnamon-screenshot --area --clipboard"]["binding"]==["<Super><Shift>S"]
assert a["gnome-system-monitor"]["binding"]==["<Control><Shift>Escape"]
assert a["cinnamon-settings"]["binding"]==["<Super>i"]
assert a["copyq menu"]["binding"]==["<Super>v"]
# Simulate upgrading the earlier custom accelerator; preserve an extra chord.
a["cinnamon-screenshot --area --clipboard"]["binding"]=["<Super><Shift>s","<Alt>Print"]
json.dump(d,open(p,"w"),sort_keys=True)
PY
if bash "$s" --verify; then echo "Captura com s minusculo foi aceita"; exit 1; fi
bash "$s" --apply
bash "$s" --verify
python3 - <<'PY'
import json,os
p=os.environ["SHORTCUT_STATE"]; d=json.load(open(p)); b="org.cinnamon.desktop.keybindings"
def custom(i): return b+".custom-keybinding:/org/cinnamon/desktop/keybindings/custom-keybindings/"+i+"/"
a={d[custom(i)]["command"]:d[custom(i)] for i in d[b]["custom-list"]}
assert a["cinnamon-screenshot --area --clipboard"]["binding"]==["<Alt>Print","<Super><Shift>S"]
# An unrelated custom binding wins, not the installer.
a["gnome-system-monitor"]["binding"]=[]
a["copyq menu"]["binding"]=[]
d[custom("custom9")]["binding"]=["<Super>x","<Shift><Control>Escape","<Super>v"]
json.dump(d,open(p,"w"),sort_keys=True)
PY
if bash "$s" --apply; then echo "Conflito foi aceito"; exit 1; fi
if bash "$s" --verify; then echo "Conflito nao foi detectado"; exit 1; fi
python3 - <<'PY'
import os,json
d=json.load(open(os.environ["SHORTCUT_STATE"])); b="org.cinnamon.desktop.keybindings"
assert d[b+".custom-keybinding:/org/cinnamon/desktop/keybindings/custom-keybindings/custom9/"]["binding"]==["<Super>x","<Shift><Control>Escape","<Super>v"]
PY
echo '[OK] Cinnamon: migracao captura, gerenciador, idempotencia, conflitos preservados, verify somente leitura'
