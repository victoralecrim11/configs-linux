#!/usr/bin/env bash
# Nenhuma rede/sudo/instalacao real; testes de plano e funcoes mockadas.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/platform.sh"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/pacman.sh"
source "$ROOT/lib/docker.sh"
for pair in 'mint-27 ubuntu resolute' 'mint-22.3 ubuntu noble' 'lmde-7 debian trixie' 'debian-12 debian bookworm' 'debian-13 debian trixie' 'ubuntu-26.04 ubuntu resolute'; do
  read -r fixture base suite <<< "$pair"
  detect_platform "$ROOT/tests/fixtures/$fixture.os-release"
  [[ "$(docker_apt_base)" == "$base $suite" ]]
done
detect_platform "$ROOT/tests/fixtures/ubuntu-future.os-release"
! docker_apt_base
for fixture in mint-27 lmde-7 debian-13 ubuntu-26.04 fedora-45 cachyos arch opensuse; do
  export XDG_CURRENT_DESKTOP=X-Cinnamon
  args=(--dry-run --os-release "$ROOT/tests/fixtures/$fixture.os-release")
  out="$(bash "$ROOT/install.sh" --profile dev-fullstack --with-docker "${args[@]}")"
  grep -Fq 'Docker Engine + Docker CLI + Compose' <<< "$out"
  grep -Fq 'Docker Desktop opcional' <<< "$out"
  out="$(bash "$ROOT/install.sh" --docker-only --with-docker-desktop "${args[@]}" 2>&1)"
  grep -Fq 'Docker Engine + Docker CLI + Compose' <<< "$out"
  case "$fixture" in opensuse) grep -Fq 'nao suportada' <<< "$out" ;; *) grep -Fq 'checksum oficial' <<< "$out" ;; esac
  out="$(bash "$ROOT/install.sh" --profile dev-fullstack "${args[@]}")"
  ! grep -Fq 'Docker Engine + Docker CLI + Compose' <<< "$out"
done
! bash "$ROOT/install.sh" --profile premium --with-docker-desktop --dry-run >/dev/null 2>&1
! bash "$ROOT/install.sh" --docker-only --profile dev-fullstack --dry-run >/dev/null 2>&1
! bash "$ROOT/install.sh" --browsers-only --with-chrome --with-docker-desktop --dry-run >/dev/null 2>&1
# Motor existente nunca reinstalado; Compose/Buildx verificados, Podman bloqueado.
(
  has_package() { [[ "$1" == podman-docker ]]; }
  package_install_optional() { echo 'Unexpected installation'; exit 99; }
  ! setup_docker_engine
  ! setup_docker_desktop
)
(
  has_package() { return 1; }
  docker_engine_installed() { return 0; }
  docker_compose_installed() { return 0; }
  docker_buildx_installed() { return 0; }
  package_install_optional() { exit 99; }
  docker_prepare_vendor_repo() { exit 99; }
  setup_docker_engine
)
(
  docker_desktop_installed() { return 0; }
  docker_fetch() { exit 99; }
  setup_docker_desktop
)
for asset in docker-desktop-amd64.deb docker-desktop-x86_64.rpm docker-desktop-x86_64.pkg.tar.zst; do
  [[ "$(docker_desktop_sha256 "$asset")" =~ ^[a-f0-9]{64}$ ]]
done
echo '[OK] Docker: bases APT, simulacao multidistro, escopo, conflitos e idempotencia'
