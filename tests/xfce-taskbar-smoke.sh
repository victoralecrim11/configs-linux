#!/usr/bin/env bash
# Simula xfconf-query, sem tocar no painel nem iniciar um desktop.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
export XDG_STATE_HOME="$tmp/state"
export XFCONF_FIXTURE="$tmp/xfconf.json" XFCONF_LOG="$tmp/xfconf.log"
export PATH="$tmp/bin:$PATH"
export XDG_CURRENT_DESKTOP=XFCE XDG_SESSION_TYPE=x11 DISPLAY=:99 DBUS_SESSION_BUS_ADDRESS=fixture
cat > "$tmp/bin/xfconf-query" <<'PY'
#!/usr/bin/env python3
import json
import os
from pathlib import Path
import sys

args = sys.argv[1:]
assert args[:2] == ["-c", "xfce4-panel"], args
state = Path(os.environ["XFCONF_FIXTURE"])
data = json.loads(state.read_text())
if args[2:] == ["-l"]:
    print("\n".join(data))
    sys.exit()
key = args[args.index("-p") + 1]
if "-s" in args:
    assert key.endswith("/show-labels"), key
    assert data[key.rsplit("/", 1)[0]] == "tasklist", key
    if key == os.environ.get("FAIL_SET"):
        sys.exit(1)
    if key not in data:
        assert "-n" in args and args[args.index("-t")+1] == "bool"
    else:
        assert "-n" not in args
    data[key] = args[args.index("-s") + 1]
elif "-r" in args:
    assert key.endswith("/show-labels")
    data.pop(key)
else:
    if key not in data:
        sys.exit(1)
    print(data[key])
    sys.exit()
state.write_text(json.dumps(data))
with open(os.environ["XFCONF_LOG"], "a") as f:
    f.write(" ".join(args) + "\n")
PY
chmod +x "$tmp/bin/xfconf-query"
reset_fixture() {
  cat > "$XFCONF_FIXTURE" <<'JSON'
{
  "/plugins/plugin-5": "tasklist",
  "/plugins/plugin-5/show-labels": "true",
  "/plugins/plugin-5/grouping": "1",
  "/plugins/plugin-21": "tasklist",
  "/plugins/plugin-88": "launcher",
  "/plugins/plugin-88/show-labels": "true",
  "/panels/panel-1/size": "48"
}
JSON
  : > "$XFCONF_LOG"
}
run() { bash "$ROOT/install.sh" --xfce-taskbar "$@"; }
reset_fixture
for mode in icons labels restore status; do
  grep -q SIMULACAO <<< "$(run "$mode" --dry-run)"
done
[[ ! -s "$XFCONF_LOG" ]]
[[ ! -e "$XDG_STATE_HOME" ]]
# Legacy installs did not record before; never guess or reset the whole panel.
if run restore >/dev/null 2>&1; then exit 1; fi
[[ ! -s "$XFCONF_LOG" ]]
# Existing and missing bool: discover ID and create only if needed.
run icons
grep -q 'plugin-5/show-labels -s false' "$XFCONF_LOG"
grep -q 'plugin-21/show-labels -n -t bool -s false' "$XFCONF_LOG"
[[ "$(wc -l < "$XFCONF_LOG")" == 2 ]]
status="$(run status)"
[[ "$(grep -c 'somente icones' <<< "$status")" == 2 ]]
run icons
[[ "$(wc -l < "$XFCONF_LOG")" == 2 ]]
snapshot="$XDG_STATE_HOME/linux-hybrid-v2/xfce-taskbar/original.tsv"
grep -Fxq $'/plugins/plugin-5/show-labels\ttrue' "$snapshot"
grep -Fxq $'/plugins/plugin-21/show-labels\tunset' "$snapshot"
# Exact restore after a separate process and repeated application.
bash "$ROOT/install.sh" --restore-desktop --dry-run | grep -q SIMULACAO
bash "$ROOT/install.sh" --restore-desktop
python3 - <<'PYTEST'
import json, os
data = json.load(open(os.environ["XFCONF_FIXTURE"]))
assert data["/plugins/plugin-5/show-labels"] == "true"
assert "/plugins/plugin-21/show-labels" not in data
assert data["/plugins/plugin-88/show-labels"] == "true"
assert data["/panels/panel-1/size"] == "48"
PYTEST
run restore  # idempotent
run icons
run labels
python3 - <<'PY'
import json, os
with open(os.environ["XFCONF_FIXTURE"]) as f:
    data = json.load(f)
assert data["/plugins/plugin-5/show-labels"] == "true"
assert data["/plugins/plugin-21/show-labels"] == "true"
assert data["/plugins/plugin-88/show-labels"] == "true"
assert data["/plugins/plugin-5/grouping"] == "1"
assert data["/panels/panel-1/size"] == "48"
PY
# Failure on the second tasklist rolls back the first.
reset_fixture
if FAIL_SET=/plugins/plugin-21/show-labels run icons >/dev/null 2>&1; then exit 1; fi
grep -q 'plugin-5/show-labels -s true' "$XFCONF_LOG"
python3 - <<'PY'
import json, os
with open(os.environ["XFCONF_FIXTURE"]) as f:
    data = json.load(f)
assert data["/plugins/plugin-5/show-labels"] == "true"
assert "/plugins/plugin-21/show-labels" not in data
PY
: > "$XFCONF_LOG"
# Guard alternate desktops, missing graphical environment and profile mixing.
if XDG_CURRENT_DESKTOP=KDE run icons >/dev/null 2>&1; then exit 1; fi
if DISPLAY= DBUS_SESSION_BUS_ADDRESS= run icons >/dev/null 2>&1; then exit 1; fi
if bash "$ROOT/install.sh" --restore-desktop --profile dev-fullstack --dry-run >/dev/null 2>&1; then exit 1; fi
if run icons --profile dev-fullstack --dry-run >/dev/null 2>&1; then exit 1; fi
if run icons --xfce-magic-lamp on --dry-run >/dev/null 2>&1; then exit 1; fi
[[ ! -s "$XFCONF_LOG" ]]
printf '{"%s":"launcher"}\n' '/plugins/plugin-2' > "$XFCONF_FIXTURE"
if run icons >/dev/null 2>&1; then exit 1; fi
[[ ! -s "$XFCONF_LOG" ]]
for profile in dev-fullstack; do
  out="$(bash "$ROOT/install.sh" --profile "$profile" --dry-run --os-release "$ROOT/tests/fixtures/mint-22.3.os-release")"
  grep -q 'Comum XFCE: barra nativa com somente icones' <<< "$out"
done
# Integration with the real common-desktop dispatch, stubbing unrelated tasks.
reset_fixture
(
  source "$ROOT/lib/common-desktop.sh"
source "$ROOT/lib/profile-policy.sh"
  PROJECT_ROOT="$ROOT" DESKTOP_KIND=xfce
  setup_flatpak_discover() { :; }
  setup_whatsie() { :; }
  package_install_optional() { :; }
  fc-cache() { :; }
  warn() { printf '%s\n' "$*" >&2; }
  setup_common_desktop
)
[[ "$(wc -l < "$XFCONF_LOG")" == 2 ]]
echo '[OK] XFCE: somente icones em todos os perfis, multiplos IDs, dry-run, idempotencia, reversao e preservacao de outros plugins'
