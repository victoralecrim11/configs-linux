#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fixture="$ROOT/tests/fixtures/mint-22.3.os-release"
run() {
  env HOME="$tmp/home" XDG_STATE_HOME="$tmp/state" XDG_CONFIG_HOME="$tmp/config" \
    XDG_CURRENT_DESKTOP=XFCE XDG_SESSION_TYPE=x11 DISPLAY=:99 DBUS_SESSION_BUS_ADDRESS=fixture \
    bash "$ROOT/install.sh" --os-release "$fixture" --dry-run "$@"
}
for mode in on off status; do
  out="$(run --xfce-magic-lamp "$mode")"
  grep -q 'SIMULACAO' <<< "$out"
done
[[ ! -e "$tmp/state" && ! -e "$tmp/config" ]]
if run --xfce-magic-lamp on --profile dev-fullstack >/dev/null 2>&1; then exit 1; fi
for desktop in Cinnamon KDE GNOME; do
  if XDG_CURRENT_DESKTOP="$desktop" XDG_SESSION_TYPE=x11 DISPLAY=:99 DBUS_SESSION_BUS_ADDRESS=fixture \
    bash "$ROOT/install.sh" --os-release "$fixture" --dry-run --xfce-magic-lamp on >/dev/null 2>&1; then exit 1; fi
done
if XDG_CURRENT_DESKTOP=XFCE XDG_SESSION_TYPE=wayland DISPLAY=:99 DBUS_SESSION_BUS_ADDRESS=fixture \
  bash "$ROOT/install.sh" --os-release "$fixture" --dry-run --xfce-magic-lamp on >/dev/null 2>&1; then exit 1; fi
if XDG_CURRENT_DESKTOP=XFCE XDG_SESSION_TYPE=x11 DISPLAY=:99 DBUS_SESSION_BUS_ADDRESS=fixture \
  bash "$ROOT/install.sh" --os-release "$ROOT/tests/fixtures/lmde-7.os-release" --dry-run --xfce-magic-lamp on >/dev/null 2>&1; then exit 1; fi
! grep -q 'Magic Lamp opcional' <<< "$(run --profile dev-fullstack)"
echo '[OK] XFCE: dry-run sem escrita; bloqueios de desktop, Wayland, LMDE e perfil combinado'
# Schemas isolados exercitam Gio real sem tocar no dconf do usuario.
mkdir -p "$tmp/schemas"
cat > "$tmp/schemas/org.fixture.gschema.xml" <<'XML'
<schemalist>
  <schema id="com.linuxmint.desktop" path="/com/linuxmint/desktop/">
    <key name="xfce-window-manager" type="s"><default>'xfwm4-composite'</default></key>
  </schema>
  <schema id="org.compiz.core">
    <key name="active-plugins" type="as"><default>['core','composite','opengl','decor','move','resize','grid']</default></key>
  </schema>
  <schema id="org.compiz.animation">
    <key name="minimize-effects" type="as"><default>['animation:Zoom']</default></key>
    <key name="minimize-durations" type="ai"><default>[200]</default></key>
    <key name="minimize-matches" type="as"><default>['any']</default></key>
    <key name="minimize-options" type="as"><default>['']</default></key>
    <key name="unminimize-effects" type="as"><default>['animation:Glide 2']</default></key>
    <key name="unminimize-durations" type="ai"><default>[200]</default></key>
    <key name="unminimize-matches" type="as"><default>['any']</default></key>
    <key name="unminimize-options" type="as"><default>['']</default></key>
  </schema>
</schemalist>
XML
glib-compile-schemas --strict "$tmp/schemas"
GSETTINGS_BACKEND=memory GSETTINGS_SCHEMA_DIR="$tmp/schemas" XDG_CONFIG_HOME="$tmp/config" \
  COMPIZ_CONFIG_PROFILE=mint /usr/bin/python3 - "$ROOT" "$tmp" <<'PY'
import runpy, sys
from pathlib import Path
from gi.repository import GLib
root, tmp = map(Path, sys.argv[1:])
mod = runpy.run_path(str(root / "scripts/xfce-magic-lamp.py"))
settings = {group: mod["settings_for"](group) for group in mod["SCHEMAS"]}
path = tmp / "magic.json"
wm, core, animation = (settings[x] for x in ("wm", "core", "animation"))
animation.set_value("minimize-durations", GLib.Variant("ai", [222]))
mod["check_profile"]()
mod["enable"](settings, path)
assert wm.get_string("xfce-window-manager") == "compiz"
assert path.exists()
assert core.get_strv("active-plugins")[-2:] == ["grid", "animation"]
for event in ("minimize", "unminimize"):
    assert animation.get_strv(event + "-effects") == ["animation:Magic Lamp"]
    assert animation.get_value(event + "-durations").unpack() == [350]
snapshot = path.read_bytes()
mod["enable"](settings, path)
assert path.read_bytes() == snapshot
animation.set_value("minimize-durations", GLib.Variant("ai", [444]))
try:
    mod["disable"](settings, path)
except RuntimeError:
    pass
else:
    raise AssertionError("Edicao externa sobrescrita")
animation.set_value("minimize-durations", GLib.Variant("ai", [350]))
mod["disable"](settings, path)
assert not path.exists()
assert wm.get_string("xfce-window-manager") == "xfwm4-composite"
assert wm.get_user_value("xfce-window-manager") is None
assert animation.get_value("minimize-durations").unpack() == [222]
assert animation.get_user_value("unminimize-effects") is None
assert "animation" not in core.get_strv("active-plugins")
core.set_strv("active-plugins", ["core"])
try:
    mod["enable"](settings, path)
except RuntimeError:
    pass
else:
    raise AssertionError("Perfil sem decoracao aceito")
assert not path.exists()
print("[OK] Gio isolado: efeitos, backup, preservacao de plugins, conflito e restauracao")
PY
