#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/downloader-studio.sh"
source "$ROOT/lib/profile-policy.sh"
source "$ROOT/lib/platform.sh"
export XDG_CURRENT_DESKTOP=Cinnamon
if [[ "$(uname -m)" == x86_64 ]]; then
  for fixture in lmde-7 mint-22.3 mint-27 debian-13 ubuntu-26.04 cachyos arch; do
    args=(--os-release "$ROOT/tests/fixtures/$fixture.os-release" --dry-run)
    out="$(bash "$ROOT/install.sh" "${args[@]}" --with-downloader-studio)"
    grep -Fq 'Video Downloader Studio: repositorio assinado' <<< "$out"
    grep -Fq 'Modulos solicitados: downloader-studio' <<< "$out"
    out="$(bash "$ROOT/install.sh" "${args[@]}" --with-all-tools)"
    grep -Fq 'Video Downloader Studio: repositorio assinado' <<< "$out"
    out="$(bash "$ROOT/install.sh" "${args[@]}")"
    ! grep -q 'Video Downloader Studio' <<< "$out"
  done
fi
for mode in --detect --status --docker-only --warp-only; do
  if bash "$ROOT/install.sh" "$mode" --with-downloader-studio --dry-run >/dev/null 2>&1; then exit 1; fi
done
DISTRO_BACKEND=lmde DISTRO_VERSION=7 DESKTOP_KIND=cinnamon
[[ "$(studio_backend x86_64)" == apt ]]
! studio_backend aarch64
DISTRO_BACKEND=fedora DISTRO_VERSION=44
[[ "$(studio_backend x86_64)" == dnf ]]
DISTRO_BACKEND=zypper
! studio_backend x86_64
# Fingerprint is checked exactly, rejects the wrong signing key.
gpg() { printf 'pub:::::::::\nfpr:::::::::%s:\n' "$TEST_KEY"; }
TEST_KEY="$STUDIO_KEY_FINGERPRINT"
studio_verify_key mock mock
TEST_KEY=0000000000000000000000000000000000000000
! studio_verify_key mock mock
echo '[OK] Studio: plano opt-in/all-tools, compatibilidade, fingerprint e modos isolados'
