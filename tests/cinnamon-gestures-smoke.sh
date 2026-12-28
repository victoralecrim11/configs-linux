#!/usr/bin/env bash
# Fixture isolada: nenhum gesto real, GSettings, sudo ou pacote do host.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_STATE_HOME="$tmp/state" XDG_CURRENT_DESKTOP=X-Cinnamon XDG_SESSION_TYPE=x11
export CINNAMON_GESTURE_MODULE="$tmp/cs_gestures.py" GESTURE_STATE="$tmp/settings.json"
mkdir -p "$HOME" "$tmp/bin"
export PATH="$tmp/bin:$PATH"
cat > "$CINNAMON_GESTURE_MODULE" <<'PY'
ACTIONS = ["EXEC", "TOGGLE_OVERVIEW", "TOGGLE_DESKTOP", "TOGGLE_EXPO", "SWITCH_WINDOWS"]
PRESET = "TOGGLE_OVERVIEW::follow"
def setting_to_string(action, phase):
    return f"{action}::{phase}"
PY
cat > "$tmp/bin/gsettings" <<'PY'
#!/usr/bin/env python3
import json, os, sys
p=os.environ["GESTURE_STATE"]; d=json.load(open(p))
op,s,*args=sys.argv[1:]
assert s=="org.cinnamon.gestures"
if op=="list-keys": print("\n".join(d))
elif op=="get": print(d[args[0]])
elif op=="writable": print("false" if os.getenv("LOCK_KEY")==args[0] else "true")
elif op=="set": d[args[0]]=args[1]; json.dump(d,open(p,"w"),sort_keys=True)
else: sys.exit(1)
PY
for app in xdotool touchegg systemctl; do
  printf '#!/usr/bin/env bash\nexit 0\n' > "$tmp/bin/$app"
done
chmod +x "$tmp/bin/"*
python3 - <<'PY'
import json,os
d={f"swipe-{direction}-{fingers}":"''" for fingers in (3,4) for direction in ("left","right","up","down")}
d.update({"enabled":"false","pinch-in-2":"'ZOOM'","tap-3":"'MEDIA'","swipe-down-4":"'PERSONAL'"})
json.dump(d,open(os.environ["GESTURE_STATE"],"w"),sort_keys=True)
PY
s="$ROOT/scripts/gestos-touchpad-cinnamon.sh"
cp "$GESTURE_STATE" "$tmp/before"
bash "$s" --dry-run
bash "$s" --supported
if XDG_SESSION_TYPE=wayland bash "$s" --apply; then exit 1; fi
if LOCK_KEY=swipe-left-3 bash "$s" --apply; then exit 1; fi
cmp "$GESTURE_STATE" "$tmp/before"
if bash "$s" --verify; then exit 1; fi
bash "$s" --apply
bash "$s" --verify
cp "$GESTURE_STATE" "$tmp/after"
bash "$s" --apply
cmp "$GESTURE_STATE" "$tmp/after"
python3 - <<'PY'
import json, os
d=json.load(open(os.environ["GESTURE_STATE"]))
assert d["enabled"]=="true"
assert d["swipe-left-3"]==d["swipe-right-3"]=="'SWITCH_WINDOWS::follow'"
assert d["swipe-left-4"]=="'EXEC::xdotool key --clearmodifiers ctrl+shift+Tab::end'"
assert d["swipe-right-4"]=="'EXEC::xdotool key --clearmodifiers ctrl+Tab::end'"
assert d["swipe-down-3"]=="'TOGGLE_DESKTOP::end'"
assert d["pinch-in-2"]=="'ZOOM'" and d["tap-3"]=="'MEDIA'" and d["swipe-down-4"]=="'PERSONAL'"
PY
mapfile -t backups < <(find "$XDG_STATE_HOME" -name restore.sh)
[[ "${#backups[@]}" == 1 ]]
bash "${backups[0]}"
cmp "$GESTURE_STATE" "$tmp/before"
# Formato desconhecido preserva dados e nao tenta instalar/configurar nada.
printf 'legacy\n' > "$CINNAMON_GESTURE_MODULE"
if bash "$s" --supported; then exit 1; fi
if bash "$s" --apply; then exit 1; fi
cmp "$GESTURE_STATE" "$tmp/before"
echo '[OK] Gestos: selecao nativa, abas, backup/restore, idempotencia, chaves pessoais e guardas de sessao/formato'

# O caminho comum dos tres perfis instala dependencias antes de aplicar.
(
  PROJECT_ROOT="$ROOT" DESKTOP_KIND=cinnamon
  source "$ROOT/lib/common-desktop.sh"
source "$ROOT/lib/profile-policy.sh"
  events=() installed=0 active=0
  cinnamon_session_ok() { return 0; }
  setup_flatpak_discover() { :; }
  setup_whatsie() { :; }
  warn() { return 1; }
  info() { :; }
  command() {
    case "$2" in
      touchegg|xdotool) (( installed ));;
      *) return 0;;
    esac
  }
  fc-cache() { :; }
  gsettings() { :; }
  package_install_optional() {
    if [[ "$2" == touchegg ]]; then
      [[ "$*" == "Gestos touchpad Cinnamon touchegg xdotool" ]]
      installed=1; events+=(deps)
    fi
  }
  systemctl() { (( active )); }
  sudo() { [[ "$*" == "systemctl enable --now touchegg.service" ]]; active=1; events+=(service); }
  bash() {
    case "$1:$2" in
      */botoes-cinnamon.sh:--apply) : ;;
      */atalhos-windows-cinnamon.sh:--apply) : ;;
      */gestos-touchpad-cinnamon.sh:--supported) : ;;
      */gestos-touchpad-cinnamon.sh:--apply) (( installed && active )); events+=(gestures);;
      *) return 1 ;;
    esac
  }
  setup_common_desktop
  [[ "${events[*]}" == 'deps service gestures' ]]
  events=()
  setup_common_desktop
  [[ "${events[*]}" == gestures ]]
)
echo '[OK] Gestos: integracao comum, dependencias e daemon antes de aplicar; sem reinstalacao'
