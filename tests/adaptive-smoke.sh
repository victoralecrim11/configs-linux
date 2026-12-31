#!/usr/bin/env bash
# Fixture tests: no real package transactions or external network.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
for fixture in mint-27 ubuntu-future debian-12 fedora-45 arch opensuse; do
  for profile in dev-fullstack; do
    out="$(XDG_CURRENT_DESKTOP=X-Cinnamon bash "$ROOT/install.sh" --dry-run --profile "$profile" --os-release "$ROOT/tests/fixtures/$fixture.os-release")"
    grep -q 'Desktop: cinnamon' <<< "$out"
    grep -q 'SIMULACAO' <<< "$out"
    if grep -qE 'PPA isac322/krema|OBS Debian_13|Krema: AUR' <<< "$out"; then exit 1; fi
  done
done
out="$(XDG_CURRENT_DESKTOP=X-Cinnamon bash "$ROOT/install.sh" --dry-run --profile dev-fullstack --os-release "$ROOT/tests/fixtures/mint-27.os-release")"
grep -q 'Backend: mint' <<< "$out"
! grep -q 'Premium Cinnamon: Plank' <<< "$out"
grep -q 'Mint Software Manager' <<< "$out"
out="$(XDG_CURRENT_DESKTOP=GNOME bash "$ROOT/install.sh" --dry-run --profile dev-fullstack --os-release "$ROOT/tests/fixtures/fedora-45.os-release")"
grep -q 'Backend: fedora' <<< "$out"
grep -q 'GNOME Software' <<< "$out"
grep -q 'Dev Fullstack:' <<< "$out"
out="$(XDG_CURRENT_DESKTOP=KDE bash "$ROOT/install.sh" --dry-run --profile dev-fullstack --os-release "$ROOT/tests/fixtures/ubuntu-future.os-release")"
if grep -q 'PPA isac322/krema' <<< "$out"; then exit 1; fi
out="$(env -u XDG_CURRENT_DESKTOP bash "$ROOT/install.sh" --dry-run --profile dev-fullstack --os-release "$ROOT/tests/fixtures/arch.os-release")"
grep -q 'Desktop: other' <<< "$out"
grep -q 'Dev Fullstack:' <<< "$out"
if bash "$ROOT/install.sh" --dry-run --profile dev-fullstack --os-release "$ROOT/tests/fixtures/unknown.os-release" >/dev/null 2>&1; then exit 1; fi
echo '[OK] Deteccao independente de versao e desktop; distro desconhecida bloqueada'

source "$ROOT/lib/core.sh"
source "$ROOT/lib/pacman.sh"
source "$ROOT/lib/dev.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# Testes de alternativas APT em versoes antigas/novas.
DISTRO_BACKEND=mint
dpkg-query() { [[ "${*: -1}" == libfuse2 ]] && printf 'install ok installed'; }
apt-cache() { printf '  Candidate: (none)\n'; }
[[ "$(package_pick libfuse2t64)" == libfuse2 ]]
has_package libfuse2t64
echo '[OK] FUSE 2 antigo detectado como alternativa ao t64'
unset -f dpkg-query apt-cache
# RPM: simula repositorios, pacotes presentes e transacoes; nada chega a sudo real.
rpm() { [[ "$2" == already-installed ]]; }
dnf() { [[ "${*: -1}" != missing ]] && printf '%s\n' "${*: -1}"; }
zypper() { [[ "${*: -1}" != missing ]] && printf '<solvable name="%s"/>\n' "${*: -1}"; }
sudo() {
  printf '%s\n' "$*" >> "$tmp/log"
  if [[ " $* " == *' --assumeno '* ]]; then
    if [[ "${REMOVE_TEST:-0}" == 1 ]]; then printf 'Removing:\n'; fi
    printf 'Transaction Summary\n'
    return 1
  fi
  if [[ " $* " == *' --dry-run '* && "${REMOVE_TEST:-0}" == 1 ]]; then
    printf 'The following package is going to be removed:\n'
  fi
}
for DISTRO_BACKEND in fedora zypper; do
  : > "$tmp/log"
  [[ "$(package_resolve openjdk-21-jdk)" == java-21-openjdk-devel ]]
  package_install_safe Teste openjdk-21-jdk already-installed missing
  grep -q 'install.*java-21-openjdk-devel' "$tmp/log"
  if grep -qE 'missing|already-installed|allowerasing' "$tmp/log"; then exit 1; fi
  : > "$tmp/log"
  if ( REMOVE_TEST=1; package_install_safe Teste openjdk-21-jdk ) > /dev/null 2>&1; then
    echo '[ERRO] Remocao aceita'; exit 1
  fi
  [[ "$(wc -l < "$tmp/log")" -eq 1 ]]
done
echo '[OK] DNF/Zypper: candidatos, deduplicacao, ausentes e bloqueio de remocao'
