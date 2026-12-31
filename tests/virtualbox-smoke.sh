#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/platform.sh"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/pacman.sh"
source "$ROOT/lib/virtualbox.sh"
for pair in 'lmde-7 trixie' 'debian-12 bookworm' 'debian-13 trixie' 'mint-22.3 noble' 'mint-27 resolute' 'ubuntu-26.04 resolute'; do
  read -r fixture suite <<< "$pair"
  detect_platform "$ROOT/tests/fixtures/$fixture.os-release"
  [[ "$(virtualbox_apt_suite)" == "$suite" ]]
done
detect_platform "$ROOT/tests/fixtures/ubuntu-future.os-release"
! virtualbox_apt_suite
for fixture in lmde-7 debian-13 mint-27 ubuntu-26.04 fedora-45 cachyos arch opensuse; do
  args=(--dry-run --os-release "$ROOT/tests/fixtures/$fixture.os-release")
  for profile in dev-fullstack; do
    out="$(bash "$ROOT/install.sh" --profile "$profile" --with-virtualbox "${args[@]}")"
    grep -Fq 'VirtualBox: virtualizacao' <<< "$out"
  done
  out="$(bash "$ROOT/install.sh" --virtualbox-only "${args[@]}")"
  grep -Fq 'VirtualBox: virtualizacao' <<< "$out"
  case "$fixture" in lmde-7) grep -Fq 'suite trixie' <<< "$out" ;; cachyos|arch) grep -Fq 'virtualbox-host-dkms' <<< "$out" ;; esac
  out="$(bash "$ROOT/install.sh" --profile dev-fullstack "${args[@]}")"
  ! grep -Fq 'VirtualBox: virtualizacao' <<< "$out"
done
for conflict in '--profile dev-fullstack' '--docker-only' '--tools-only' '--browsers-only --with-chrome' '--detect' '--status' '--diagnose-ram'; do
  read -ra args <<< "$conflict"
  ! bash "$ROOT/install.sh" --virtualbox-only --dry-run "${args[@]}" >/dev/null 2>&1
done
# APT: candidatos de outra suite ou repositorio nao sao aceitos.
apt-cache() {
  case "$1:$2" in
    pkgnames:virtualbox-) printf '%s\n' virtualbox-7.2 virtualbox-dkms virtualbox-8.0 virtualbox-7.1 ;;
    madison:virtualbox-8.0) echo 'virtualbox-8.0 | 8.0.1 | https://download.virtualbox.org/virtualbox/debian noble/contrib amd64 Packages' ;;
    madison:virtualbox-7.2) echo 'virtualbox-7.2 | 7.2.24-1~Debian~trixie | https://download.virtualbox.org/virtualbox/debian trixie/contrib amd64 Packages' ;;
    *) : ;;
  esac
}
[[ "$(virtualbox_apt_pick trixie)" == 'virtualbox-7.2=7.2.24-1~Debian~trixie' ]]
! virtualbox_apt_pick bookworm
# Uma instalacao existente e preservada mesmo que o driver falhe.
(
  virtualbox_installed() { return 0; }
  virtualbox_driver_available() { return 1; }
  virtualbox_install_apt() { exit 99; }
  ! setup_virtualbox
)
echo '[OK] VirtualBox: bases, selecao Oracle, simulacao multidistro, escopo e preservacao'
