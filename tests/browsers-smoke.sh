#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
bash -n lib/browsers.sh install.sh
plan="$(bash install.sh --browsers-only --with-chrome --with-edge --dry-run --os-release tests/fixtures/mint-27.os-release)"
grep -Fq 'Google Chrome' <<<"$plan"
grep -Fq 'Microsoft Edge' <<<"$plan"
if bash install.sh --browsers-only --dry-run >/dev/null 2>&1; then exit 1; fi
if bash install.sh --profile premium --with-edge --dry-run >/dev/null 2>&1; then exit 1; fi
source lib/browsers.sh
source lib/system-tools.sh
source lib/install-status.sh
WITH_CHROME=1 WITH_EDGE=1
[[ "$(install_status_requested_extras)" == chrome,edge ]]
[[ "$(install_status_extras chrome,edge)" == $'google-chrome-stable\nmicrosoft-edge-stable' ]]
has_package() { return 0; }
info() { :; }
setup_requested_browsers
echo "PASS: browsers opt-in, dry-run and installed package handling"
