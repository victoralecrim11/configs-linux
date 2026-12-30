#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd -- "$(dirname -- "$0")/.." && pwd)"
source "$ROOT/lib/warp.sh"
source "$ROOT/lib/profile-policy.sh"
source "$ROOT/lib/install-status.sh"
check_apt() {
  DISTRO_BACKEND="$1" DISTRO_VERSION="$2" DISTRO_CODENAME="$3" DISTRO_UBUNTU_CODENAME=""
  [[ "$(warp_apt_suite)" == "$4" && "$(warp_backend x86_64)" == apt ]]
}
check_apt lmde 7 gigi trixie
check_apt lmde 6 faye bookworm
check_apt mint 22.3 zena noble
check_apt mint 21.3 virginia jammy
check_apt debian 13 trixie trixie
check_apt ubuntu 26.04 resolute resolute
! warp_backend i686
DISTRO_BACKEND=fedora DISTRO_VERSION=44
[[ "$(warp_backend aarch64)" == dnf ]]
DISTRO_VERSION=45
! warp_backend x86_64
DISTRO_BACKEND=pacman
! warp_backend x86_64
! profile_has all-tools warp
WITH_WARP=1
[[ "$(install_status_requested_extras)" == warp ]]
WITH_WARP=0
[[ "$(install_status_requested_extras)" == none ]]
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
# Simulação de instalação: nenhum comando administrativo ou de rede real é executado.
info() { :; }
warn() { :; }
warp_systemd_ready() { :; }
warp_apt_repo() { echo repo >> "$work/log"; [[ "$FAIL_REPO" == 0 ]]; }
warp_installed() { [[ -f "$work/installed" ]]; }
package_native_installed() { [[ "$1" == cloudflare-mesh && "$MESH" == 1 ]]; }
confirm() { :; }
package_install_safe() {
  echo "$*" >> "$work/log"
  if [[ "$*" == *'Cloudflare WARP cloudflare-warp'* ]]; then touch "$work/installed"; fi
}
sudo() {
  if [[ "$1" == test ]]; then [[ "$PRIOR" == 1 ]]; else echo "$*" >> "$work/log"; fi
}
warp_manual_login() { echo autostart >> "$work/log"; }
DISTRO_BACKEND=lmde DISTRO_VERSION=7 MESH=0 PRIOR=0 FAIL_REPO=0
setup_warp
grep -Fxq 'systemctl disable --now warp-svc.service' "$work/log"
grep -Fxq autostart "$work/log"
: > "$work/log"
setup_warp
[[ ! -s "$work/log" ]]
rm "$work/installed"
PRIOR=1
setup_warp
! grep -q systemctl "$work/log"
! grep -q autostart "$work/log"
rm "$work/installed"
: > "$work/log"
MESH=1
! setup_warp
[[ ! -s "$work/log" ]]
MESH=0 FAIL_REPO=1
! setup_warp
[[ ! -f "$work/installed" ]]
# Testa a integração CLI e o isolamento do módulo com fixtures reais.
fixture="$ROOT/tests/fixtures/lmde-7.os-release"
out="$(bash "$ROOT/install.sh" --warp-only --dry-run --os-release "$fixture")"
grep -q 'APT GA (trixie)' <<< "$out"
for profile in premium dev-fullstack full; do
  out="$(bash "$ROOT/install.sh" --profile "$profile" --with-warp --dry-run --os-release "$fixture")"
  grep -q 'APT GA (trixie)' <<< "$out"
  out="$(bash "$ROOT/install.sh" --profile "$profile" --dry-run --os-release "$fixture")"
  ! grep -q 'Cloudflare WARP:' <<< "$out"
done
out="$(bash "$ROOT/install.sh" --warp-only --dry-run --os-release "$ROOT/tests/fixtures/cachyos.os-release" 2>&1)"
grep -q 'sem repositorio oficial' <<< "$out"
! bash "$ROOT/install.sh" --warp-only --profile full --dry-run >/dev/null 2>&1
! bash "$ROOT/install.sh" --with-warp --detect --dry-run >/dev/null 2>&1
echo "[OK] WARP: suporte, opt-in, dry-run, instalacao simulada e preservacao"
