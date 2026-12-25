#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/google-dev.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" XDG_CONFIG_HOME="$TMP/config"
mkdir -p "$HOME"
[[ "$(google_ide_url x86_64)" == */linux-x64/Antigravity%20IDE.tar.gz ]]
[[ "$(google_ide_url aarch64)" == */linux-arm/Antigravity%20IDE.tar.gz ]]
! google_ide_url riscv64
google_dev_path
google_dev_path
[[ "$(grep -c 'configs-linux-google PATH' "$HOME/.bashrc")" == 1 ]]
! google_sdk_installed
for name in antigravity-sdk adk; do
  mkdir -p "$(google_dev_root)/$name/bin"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$(google_dev_root)/$name/bin/python"
  chmod +x "$(google_dev_root)/$name/bin/python"
done
google_sdk_installed
dev_ai_command_exists() { [[ "$1" == antigravity-ide ]]; }
google_ide_installed
# The real tarball 2.10.0 ships a root executable and nested CLI shim.
mkdir -p "$TMP/extract/Antigravity IDE/bin" "$TMP/extract/Antigravity IDE/resources/app"
root="$TMP/extract/Antigravity IDE"
touch "$root/resources/app/product.json"
printf '#!/bin/sh\nexit 0\n' > "$root/antigravity-ide"
cp "$root/antigravity-ide" "$root/bin/antigravity-ide"
chmod +x "$root/"antigravity-ide "$root/bin/"antigravity-ide
[[ "$(google_ide_binary "$TMP/extract")" == "$root/antigravity-ide" ]]
mv "$root/antigravity-ide" "$root/antigravity"
[[ "$(google_ide_binary "$TMP/extract")" == "$root/antigravity" ]]
echo '[OK] kit Google: arquitetura, PATH idempotente e inventario SDK/IDE'
