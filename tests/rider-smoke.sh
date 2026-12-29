#!/usr/bin/env bash
# Testa o instalador Rider com tarball simulado, sem downloads ou sudo.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/profile-policy.sh"
source "$ROOT/lib/dev.sh"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home" PATH=/usr/bin:/bin
mkdir -p "$HOME" "$TMP/source/Rider/bin"
printf '#!/bin/sh\nexit 0\n' > "$TMP/source/Rider/bin/rider.sh"
chmod +x "$TMP/source/Rider/bin/rider.sh"
printf '{"productCode":"RD"}\n' > "$TMP/source/Rider/product-info.json"
tar -czf "$TMP/mock.tar.gz" -C "$TMP/source" Rider
sha256sum "$TMP/mock.tar.gz" > "$TMP/mock.sha256"
printf '{"RD":[{"downloads":{"linux":{"link":"https://download.jetbrains.com/rider/mock.tar.gz","checksumLink":"https://download.jetbrains.com/rider/mock.tar.gz.sha256"},"linuxARM64":{"link":"https://download.jetbrains.com/rider/mock.tar.gz","checksumLink":"https://download.jetbrains.com/rider/mock.tar.gz.sha256"}}}]}\n' > "$TMP/releases.json"
confirm() { return 0; }
rider_fetch() {
  case "$1" in
    https://data.services.jetbrains.com/*) cp "$TMP/releases.json" "$2" ;;
    *.sha256) cp "$TMP/mock.sha256" "$2" ;;
    *.tar.gz) cp "$TMP/mock.tar.gz" "$2" ;;
    *) return 1 ;;
  esac
}
[[ "$(rider_arch x86_64)" == linux && "$(rider_arch aarch64)" == linuxARM64 ]]
if rider_arch i686; then exit 1; fi
DESKTOP_KIND=cinnamon
if profile_has none rider || profile_has legacy-v1 rider; then exit 1; fi
profile_has rider rider
profile_has all-tools rider
DESKTOP_KIND=other
if profile_has all-tools rider; then exit 1; fi
setup_rider
rider_installed
[[ -L "$HOME/.local/bin/rider" && -x "$HOME/.local/bin/rider" ]]
grep -q '^Name=JetBrains Rider$' "$HOME/.local/share/applications/configs-linux-rider.desktop"
[[ ! -e "$HOME/.config/autostart" ]]
# Repetição não baixa nem modifica uma instalação existente.
(rider_fetch() { exit 99; }; setup_rider)
# Checksum corrompido não deve criar instalação ou atalho.
export HOME="$TMP/bad-home"
mkdir "$HOME"
printf '%064d  mock.tar.gz\n' 0 > "$TMP/mock.sha256"
if setup_rider; then exit 1; fi
[[ ! -e "$HOME/.local/opt/configs-linux-rider" && ! -e "$HOME/.local/bin/rider" ]]
# Destinos preexistentes não podem ser sobrescritos.
mkdir "$HOME/.local/opt/configs-linux-rider"
printf 'preservar\n' > "$HOME/.local/opt/configs-linux-rider/user.txt"
if setup_rider; then exit 1; fi
grep -qx preservar "$HOME/.local/opt/configs-linux-rider/user.txt"
# Plano real, rejeição em Premium/consulta e base clean sem Rider.
for profile in dev-fullstack full; do
  out="$(XDG_CURRENT_DESKTOP=X-Cinnamon bash "$ROOT/install.sh" --profile "$profile" --with-rider --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")"
  grep -Fq 'JetBrains Rider: tarball oficial' <<< "$out"
  grep -Fq 'Modulos solicitados: rider' <<< "$out"
done
out="$(bash "$ROOT/install.sh" --profile dev-fullstack --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")"
if grep -Fq 'JetBrains Rider: tarball oficial' <<< "$out"; then exit 1; fi
if bash "$ROOT/install.sh" --profile premium --with-rider --dry-run >/dev/null 2>&1; then exit 1; fi
if bash "$ROOT/install.sh" --status --with-rider >/dev/null 2>&1; then exit 1; fi
echo '[OK] Rider: arquitetura, modulo, instalacao simulada, checksum, idempotencia e plano'
