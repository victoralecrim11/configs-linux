#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin"
export PANEL_FIXTURE="$TMP/panel.json"
cat > "$PANEL_FIXTURE" <<'JSON'
{"panels-enabled":["1:0:left"],"panels-autohide":["1:true"],"panels-height":["1:40"],"enabled-applets":["panel1:right:0:calendar@cinnamon.org:2","panel1:left:0:menu@cinnamon.org:1"]}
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
assert d["panels-autohide"] == ["1:false"]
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
# General (non-compact) path and multi-panel protection.
cinnamon_panel_for_dock on
python3 - "$PANEL_FIXTURE" <<'PY'
import json,sys
p=sys.argv[1]
with open(p) as f: d=json.load(f)
assert d["panels-enabled"] == ["1:0:top"]
assert d["panels-autohide"] == ["1:false"]
d["panels-enabled"].append("2:1:right")
with open(p,"w") as f: json.dump(d,f)
PY
cp "$PANEL_FIXTURE" "$TMP/multiple.json"
cinnamon_panel_for_dock on
cmp "$PANEL_FIXTURE" "$TMP/multiple.json"
python3 - "$PANEL_FIXTURE" <<'PY'
import json,sys
p=sys.argv[1]
with open(p) as f: d=json.load(f)
d["panels-enabled"].pop()
with open(p,"w") as f: json.dump(d,f)
PY
cinnamon_panel_for_dock off
# Add native grouped task list to the fixture, then verify centered layout.
python3 - "$PANEL_FIXTURE" <<'PY'
import json,sys
p=sys.argv[1]
with open(p) as f: d=json.load(f)
d["enabled-applets"].append("panel1:left:1:grouped-window-list@cinnamon.org:3")
with open(p,"w") as f: json.dump(d,f)
PY
cinnamon_windows11_panel
cinnamon_windows11_panel
python3 - "$PANEL_FIXTURE" <<'PY'
import json,sys
with open(sys.argv[1]) as f: d=json.load(f)
assert d["panels-enabled"]==["1:0:bottom"]
assert d["panels-autohide"]==["1:false"]
assert d["panels-height"]==["1:48"]
assert set(d["enabled-applets"])=={"panel1:center:0:menu@cinnamon.org:1","panel1:center:1:grouped-window-list@cinnamon.org:3","panel1:right:0:calendar@cinnamon.org:2"}
PY
out="$(bash "$ROOT/scripts/atalhos-windows-cinnamon.sh" --dry-run)"
for binding in '<Super>e' '<Super>l' '<Super>Tab' '<Super><Shift>S' '<Control><Shift>Escape' '<Super>v'; do
  grep -Fq "$binding" <<< "$out"
done
python3 - "$ROOT/assets/cinnamon-catppuccin-skyline.svg" <<'PY'
import xml.etree.ElementTree as ET,sys
ET.parse(sys.argv[1])
PY
grep -q '^FillStartColor=49;;50;;68;;210$' "$ROOT/assets/plank-catppuccin/dock.theme"
echo "[OK] Cinnamon: painel superior visivel, retorno visivel, relogio central, atalhos dry-run e recursos Catppuccin"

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
      get) if [[ "$3" == zoom-enabled ]]; then echo true; else printf "'Linux-Hybrid-Catppuccin'\n"; fi;;
      reset) printf 'reset %s\n' "$3" >> "$log";;
      *) return 1;;
    esac
  }
  pgrep() { [[ -f "$state/running" ]]; }
  pkill() { printf 'stop\n' >> "$log"; rm -f "$state/running"; }
  nohup() { printf 'start\n' >> "$log"; touch "$state/running"; }
  unset CINNAMON_CATPPUCCIN_HIDE_MODE
  systemd-detect-virt() { return 0; }
  dock_on cinnamon-catppuccin
  grep -qx 'hide-mode none' "$log"
  grep -Fq 'Exec=bash "' "$auto"
  [[ -x "$state/plank-overlay-x11.sh" ]]
  systemd-detect-virt() { return 1; }
  dock_on cinnamon-catppuccin
  grep -qx 'hide-mode auto' "$log"
  grep -Fq 'Exec=bash "' "$auto"
  dock_autostart_enabled
  CINNAMON_CATPPUCCIN_HIDE_MODE=none dock_on cinnamon-catppuccin
  CINNAMON_CATPPUCCIN_HIDE_MODE=auto dock_on cinnamon-catppuccin
  if (CINNAMON_CATPPUCCIN_HIDE_MODE=invalid dock_on cinnamon-catppuccin) >/dev/null 2>&1; then exit 1; fi
  grep -qx 'pressure-reveal false' "$log"
  grep -qx 'position bottom' "$log"
  grep -qx 'alignment center' "$log"
  grep -qx 'zoom-enabled true' "$log"
  grep -qx 'zoom-percent 150' "$log"
  theme="$(sed -n 's/^theme //p' "$log" | tail -1)"
  [[ "$theme" == Linux-Hybrid-Catppuccin-* ]]
  grep -qx 'FadeOpacity=1' "$XDG_DATA_HOME/plank/themes/$theme/dock.theme"
  grep -qx 'FadeOpacity=0.7' "$old"
  # Plank adds comments on startup; a second application must accept
  # semantically identical settings and preserve the rewritten file.
  installed="$XDG_DATA_HOME/plank/themes/$theme/dock.theme"
  printf '\n# Automatically generated by Plank\n' >> "$installed"
  dock_on cinnamon-catppuccin
  grep -qx '# Automatically generated by Plank' "$installed"
  # Real changes must still be detected, without overwriting user files.
  sed -i 's/^FadeOpacity=1$/FadeOpacity=0.5/' "$installed"
  if (dock_on cinnamon-catppuccin) >/dev/null 2>&1; then
    echo '[ERRO] Tema divergente aceito' >&2; exit 1
  fi
  sed -i 's/^FadeOpacity=0.5$/FadeOpacity=1/' "$installed"
  ! grep -qx start "$log"
  dock_restart
  [[ "$(tail -n 2 "$log")" == $'stop\nstart' ]]
  : > "$log"
  dock_on cinnamon-macos
  grep -qx 'hide-mode intelligent' "$log"
  grep -qx 'reset theme' "$log"
  # The same restart path runs after non-Catppuccin configuration.
  ! grep -qx start "$log"
  dock_restart
  [[ "$(tail -n 2 "$log")" == $'stop\nstart' ]]
  CINNAMON_PLANK_HIDE_MODE=none dock_on cinnamon-macos
  grep -qx 'hide-mode none' "$log"
  systemd-detect-virt() { return 0; }
  dock_on cinnamon-sweet
  [[ "$(grep '^hide-mode ' "$log" | tail -1)" == 'hide-mode none' ]]
  # Old releases disabled the managed autostart, even if the dock was chosen.
  # Repair only the entry (no theme/panel writes and no restart if running).
  backup() { cp "$auto" "$state/repair-backup"; }
  printf '[Desktop Entry]\nType=Application\nName=Linux Hybrid Plank\nExec=plank\nHidden=true\nX-GNOME-Autostart-enabled=false\n' > "$auto"
  : > "$log"
  touch "$state/running"
  dock_repair
  grep -Fxq 'Hidden=true' "$state/repair-backup"
  dock_autostart_enabled
  [[ ! -s "$log" ]]
  # Existing installs where lean-startup replaced the whole entry.
  printf '[Desktop Entry]\nType=Application\nName=Manual startup\nHidden=true\n' > "$auto"
  rm -f "$state/running"
  dock_repair
  dock_autostart_enabled
  grep -Fxq 'start' "$log"
  if grep -Eq '^(stop$|position |alignment |theme |zoom-enabled )' "$log"; then exit 1; fi
  dock_off
  [[ ! -e "$auto" ]]
  if (dock_repair) >/dev/null 2>&1; then echo '[ERRO] dock off reativada'; exit 1; fi

)
echo '[OK] Catppuccin Plank: actualizacao do tema, zoom, auto-hide e reinicio isolado'

# Verify the overlay only modifies the identified Plank dock in always-visible mode.
(
  export XDG_SESSION_TYPE=x11 TEST_HIDE=none OVERLAY_LOG="$TMP/overlay.log"
  : > "$OVERLAY_LOG"
  gsettings() { if [[ "$3" == hide-mode ]]; then printf "'%s'\n" "$TEST_HIDE"; else printf "'Linux-Hybrid-Catppuccin-test'\n"; fi; }
  wmctrl() { printf '0x001 -1 plank.Plank host plank\n0x002 0 firefox.Firefox host Firefox\n'; }
  xprop() { if [[ "$3" == _NET_WM_WINDOW_TYPE ]]; then printf '_NET_WM_WINDOW_TYPE_DOCK\n'; else printf '%s\n' "$*" >> "$OVERLAY_LOG"; fi; }
  export -f gsettings wmctrl xprop
  bash "$ROOT/scripts/plank-overlay-x11.sh" --apply
  grep -Fxq -- '-id 0x001 -remove _NET_WM_STRUT_PARTIAL -remove _NET_WM_STRUT' "$OVERLAY_LOG"
  : > "$OVERLAY_LOG"
  TEST_HIDE=auto bash "$ROOT/scripts/plank-overlay-x11.sh" --apply
  [[ ! -s "$OVERLAY_LOG" ]]
)
echo '[OK] Catppuccin Plank: overlay X11 sem reserva de tela'

# All non-classic profiles select a distinct wallpaper; classic restores its snapshot.
(
  source "$ROOT/lib/cinnamon-wallpaper.sh"
  unset CINNAMON_SWEET_WALLPAPER CINNAMON_MACOS_WALLPAPER CINNAMON_MINIMALIST_WALLPAPER CINNAMON_CATPPUCCIN_WALLPAPER
  data="$TMP/wallpapers"
  export BG_LOG="$TMP/wallpaper.log"
  : > "$BG_LOG"
  info() { :; }
  gsettings() {
    case "$1" in
      writable) echo true ;;
      list-keys) echo slideshow-enabled ;;
      set) printf '%s\n' "$*" >> "$BG_LOG" ;;
      get) printf "'%s'\n" "$(sed -n 's/^set org.cinnamon.desktop.background picture-uri //p' "$BG_LOG" | tail -1)" ;;
      *) return 1 ;;
    esac
  }
  for profile in cinnamon-catppuccin cinnamon-sweet cinnamon-macos cinnamon-minimalist cinnamon-windows11 cinnamon-catppuccin cinnamon-sweet; do
    image="$(cinnamon_wallpaper_resolve "$profile" "$data")"
    [[ -s "$image" ]]
    python3 - "$image" <<'PY_SVG'
import sys,xml.etree.ElementTree as ET
ET.parse(sys.argv[1])
PY_SVG
    cinnamon_wallpaper_apply "$image"
  done
  [[ "$(grep -c 'set org.cinnamon.desktop.background.slideshow slideshow-enabled false' "$BG_LOG")" == 7 ]]
  [[ "$(grep 'set org.cinnamon.desktop.background picture-uri ' "$BG_LOG" | sort -u | wc -l)" == 5 ]]
  custom="$TMP/my wallpaper.svg"
  cp "$image" "$custom"
  [[ "$(CINNAMON_SWEET_WALLPAPER="$custom" cinnamon_wallpaper_resolve cinnamon-sweet "$data")" == "$custom" ]]
  if CINNAMON_SWEET_WALLPAPER="$TMP/missing.png" cinnamon_wallpaper_resolve cinnamon-sweet "$data"; then exit 1; fi
  if cinnamon_wallpaper_resolve cinnamon-classic "$data"; then exit 1; fi
  # Applying a wallpaper never updates the active profile on its own.
  grep -Fq 'cinnamon_wallpaper_apply "$wallpaper"' "$ROOT/scripts/perfis-cinnamon.sh"
  grep -Fq 'restore "$(cat "$state/original")"' "$ROOT/scripts/perfis-cinnamon.sh"
)
# Modern Cinnamon clears picture-uri after migrating it to picture-uri-list.
(
  source "$ROOT/lib/cinnamon-wallpaper.sh"
  info() { :; }
  gsettings() {
    case "$1" in
      writable) echo true ;;
      list-keys) if [[ "$2" == *.slideshow ]]; then echo slideshow-enabled; else echo picture-uri-list; fi ;;
      set) if [[ "$3" == picture-uri ]]; then printf '%s' "$4" > "$TMP/modern-uri"; fi ;;
      get) if [[ "$3" == picture-uri-list ]]; then printf "[{'picture-uri': <'%s'>}]\n" "$(cat "$TMP/modern-uri")"; else echo "''"; fi ;;
    esac
  }
  cinnamon_wallpaper_apply "$TMP/wallpapers/backgrounds/linux-hybrid/cinnamon-macos.svg"
)
echo '[OK] Cinnamon: wallpapers distintos, alternancia repetida, slideshow desativado e override local'

# Test the real Spice helper with local ZIP fixtures and fake GSettings/D-Bus.
python3 - "$ROOT/scripts/cinnamon-magic-lamp.py" "$TMP" <<'PY'
import importlib.util, json, os, pathlib, sys, zipfile
from unittest.mock import patch
spec = importlib.util.spec_from_file_location("lamp", sys.argv[1])
lamp = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lamp)
root = pathlib.Path(sys.argv[2])
uuid = lamp.UUID
with patch.dict(os.environ, {"XDG_DATA_HOME": str(root / "spices")}), patch.object(lamp.time, "sleep"):
    data = {
        "enabled-extensions": ["Existing@user"],
        "disabled-extensions": [uuid, "Disabled@user"],
        "desktop-effects": "false",
    }
    calls = []
    def fake_run(*args):
        if args == ("cinnamon", "--version"):
            return "Cinnamon 6.4.8"
        if args[0] == "gdbus":
            return repr(([uuid] if uuid in data["enabled-extensions"] else [],))
        if args[1] == "list-keys":
            return "\n".join(data)
        key = args[3]
        if args[1] == "writable":
            return "true"
        if args[1] == "get":
            return repr(data[key]) if isinstance(data[key], list) else data[key]
        if args[1] == "set":
            import ast
            data[key] = ast.literal_eval(args[4]) if key.endswith("extensions") else args[4]
            calls.append(key)
            return ""
        raise AssertionError(args)
    def fake_download(args, **kwargs):
        assert args[-1] == lamp.URL and "--proto-redir" in args
        archive = args[args.index("--output") + 1]
        with zipfile.ZipFile(archive, "w") as z:
            z.writestr(uuid + "/metadata.json", json.dumps({"uuid": uuid}))
            z.writestr(uuid + "/5.6/extension.js", "test")
    with patch.object(lamp, "run", side_effect=fake_run), patch.object(lamp.subprocess, "run", side_effect=fake_download) as download:
        lamp.enable()
        assert lamp.configured() and lamp.running()
        assert data["enabled-extensions"] == ["Existing@user", uuid]
        assert data["disabled-extensions"] == ["Disabled@user"]
        assert data["desktop-effects"] == "true"
        lamp.enable()
        assert download.call_count == 1
        assert calls.count("enabled-extensions") == 1
        with patch.object(lamp, "running", return_value=False):
            try:
                lamp.enable()
            except ValueError as err:
                assert "nao confirmou" in str(err)
            else:
                raise AssertionError("Extensao nao carregada aceita")
    bad = root / "unsafe.zip"
    with zipfile.ZipFile(bad, "w") as z:
        z.writestr("../escape", "invalid")
    try:
        lamp.extract_extension(bad, root / "bad-extract")
    except ValueError:
        pass
    else:
        raise AssertionError("ZIP inseguro aceito")
    assert not (root / "escape").exists()
print("[OK] Magic Lamp: install ZIP, activation, preservation, idempotence and runtime check")
PY
