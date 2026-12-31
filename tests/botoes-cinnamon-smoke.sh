#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config" XDG_STATE_HOME="$tmp/state" XDG_DATA_HOME="$tmp/data"
export GSETTINGS_BACKEND=memory GSETTINGS_SCHEMA_DIR="$tmp/schemas"
mkdir -p "$HOME" "$GSETTINGS_SCHEMA_DIR" "$XDG_CONFIG_HOME/gtk-3.0" "$XDG_CONFIG_HOME/gtk-4.0"
cat > "$GSETTINGS_SCHEMA_DIR/test.gschema.xml" <<'XML'
<schemalist>
 <enum id="test.ColorScheme"><value nick="default" value="0"/><value nick="prefer-dark" value="1"/><value nick="prefer-light" value="2"/></enum>
 <schema id="org.cinnamon.desktop.wm.preferences" path="/org/cinnamon/desktop/wm/preferences/">
  <key name="button-layout" type="s"><default>':minimize,maximize'</default></key>
  <key name="theme" type="s"><default>'Mint-Y-Blue'</default></key>
 </schema>
 <schema id="org.gnome.desktop.wm.preferences" path="/org/gnome/desktop/wm/preferences/">
  <key name="button-layout" type="s"><default>':close'</default></key>
 </schema>
 <schema id="org.cinnamon.settings-daemon.plugins.xsettings" path="/org/cinnamon/settings-daemon/plugins/xsettings/">
  <key name="overrides" type="a{sv}"><default>{'Gtk/DecorationLayout': &lt;':minimize,maximize'&gt;, 'Xft/DPI': &lt;98304&gt;}</default></key>
 </schema>
 <schema id="org.cinnamon.desktop.interface" path="/org/cinnamon/desktop/interface/">
  <key name="gtk-theme" type="s"><default>'Mint-Y-Blue'</default></key>
 </schema>
 <schema id="org.gnome.desktop.interface" path="/org/gnome/desktop/interface/">
  <key name="gtk-theme" type="s"><default>'Adwaita'</default></key>
  <key name="color-scheme" enum="test.ColorScheme"><default>'prefer-light'</default></key>
 </schema>
 <schema id="org.x.apps.portal" path="/org/x/apps/portal/">
  <key name="color-scheme" enum="test.ColorScheme"><default>'default'</default></key>
 </schema>
 <schema id="org.cinnamon.theme" path="/org/cinnamon/theme/">
  <key name="name" type="s"><default>'Mint-Y-Blue'</default></key>
 </schema>
</schemalist>
XML
glib-compile-schemas "$GSETTINGS_SCHEMA_DIR"
mkdir -p "$XDG_DATA_HOME/themes/Mint-Y-Dark-Blue/"{gtk-3.0,cinnamon,metacity-1}
for component in gtk-3.0/gtk.css cinnamon/cinnamon.css metacity-1/metacity-theme-3.xml; do
  printf 'fixture\n' > "$XDG_DATA_HOME/themes/Mint-Y-Dark-Blue/$component"
done
printf '# keep comment\n[Settings]\ngtk-theme-name=Mint-Y\ngtk-decoration-layout=:minimize,maximize\n[Other]\ngtk-decoration-layout=:close\n' > "$XDG_CONFIG_HOME/gtk-3.0/settings.ini"
printf '[Settings]\ngtk-decoration-layout=:minimize,maximize\n' > "$XDG_CONFIG_HOME/gtk-4.0/settings.ini"
printf '/* custom theme overrides */\nlabel { color: red; }\n' > "$XDG_CONFIG_HOME/gtk-4.0/gtk.css"
/usr/bin/python3 - "$ROOT/scripts/botoes-cinnamon.py" <<'PY'
import runpy,sys
from pathlib import Path
m=runpy.run_path(sys.argv[1])
from gi.repository import GLib
r=m["config_root"]()
before={name:(r/name).read_bytes() for name in m["ALLOWED_FILES"]}
plan=m["setting_plan"](True)
files, skipped=m["file_plan"](True, True)
assert plan and files and not skipped
assert before=={name:(r/name).read_bytes() for name in before}
assert not m["state_root"]().exists()
assert m["apply"](plan,files)==0
for schema in (m["WM"],m["GNOME"]):
 assert m["settings"](schema,"button-layout").get_string("button-layout")==m["LAYOUT"]
assert m["settings"](m["XSETTINGS"],"overrides").get_value("overrides").unpack()=={"Xft/DPI":98304}
for schema in (m["CIN_IFACE"],m["GNOME_IFACE"]):
 assert m["settings"](schema,"gtk-theme").get_string("gtk-theme")=="Mint-Y-Dark-Blue"
for schema in (m["GNOME_IFACE"],m["XAPP_PORTAL"]):
 assert m["settings"](schema,"color-scheme").get_string("color-scheme")=="prefer-dark"
assert m["settings"](m["CIN_THEME"],"name").get_string("name")=="Mint-Y-Dark-Blue"
css=(r/"gtk-4.0/gtk.css").read_text()
assert m["START"] in css and "label { color: red; }" in css and "#356a9c" in css
ini=(r/"gtk-3.0/settings.ini").read_text()
assert "gtk-theme-name=Mint-Y-Dark-Blue" in ini and "[Other]\ngtk-decoration-layout=:close" in ini
assert "gtk-decoration-layout=menu:minimize,maximize,close" in ini
assert not m["setting_plan"](True)
assert m["file_plan"](True, True)==([],False)
backup=next(m["state_root"]().glob("buttons-*/backup.json"))
assert m["restore"](backup)==0
assert before=={name:(r/name).read_bytes() for name in before}
assert m["settings"](m["WM"],"button-layout").get_string("button-layout")==":minimize,maximize"
assert m["settings"](m["XAPP_PORTAL"],"color-scheme").get_string("color-scheme")=="default"
# Existing symlink must not be overwritten, and other fixes remain planned.
(r/"gtk-4.0/gtk.css").unlink()
(r/"gtk-4.0/gtk.css").symlink_to(r/"gtk-3.0/settings.ini")
files, skipped=m["file_plan"](True, True)
assert skipped and all(f["name"]!="gtk-4.0/gtk.css" for f in files)
assert (r/"gtk-4.0/gtk.css").is_symlink()
print("[OK] Cinnamon/GTK: reparo, contraste, tema e portal escuros, backup, idempotencia e restore")
PY
bash "$ROOT/install.sh" --fix-window-buttons --dry-run | grep -q 'tema escuro'
! bash "$ROOT/install.sh" --fix-window-buttons --profile dev-fullstack --dry-run >/dev/null 2>&1
