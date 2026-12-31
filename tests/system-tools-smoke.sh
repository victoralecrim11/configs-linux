#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/system-tools.sh"
source "$ROOT/lib/pacman.sh"
DESKTOP_KIND=cinnamon
for backend in lmde mint debian ubuntu cachyos pacman fedora zypper; do
  DISTRO_BACKEND="$backend"
  packages="$(system_tools_packages)"
  for pkg in plocate ripgrep wine cpu-x gsmartcontrol fio smem; do
    grep -Fxq "$pkg" <<< "$packages"
  done
  ! grep -Fxq cpu-x <<< "$(system_tools_packages system-tools-flatpak)"
done
DISTRO_BACKEND=cachyos
[[ "$(package_resolve lm-sensors)" == lm_sensors ]]
DISTRO_BACKEND=zypper
[[ "$(package_resolve lm-sensors)" == sensors ]]
DESKTOP_KIND=other
! grep -Fxq wine <<< "$(system_tools_packages)"
for distro in lmde-7 mint-27 debian-13 cachyos fedora-45 opensuse; do
  for profile in dev-fullstack; do
    out="$(XDG_CURRENT_DESKTOP=Cinnamon bash "$ROOT/install.sh" --profile "$profile" --with-system-tools --dry-run --os-release "$ROOT/tests/fixtures/$distro.os-release")"
    grep -q 'plocate ripgrep' <<< "$out"
    grep -q 'wine gsmartcontrol' <<< "$out"
    grep -q 'CPU-X via Flatpak' <<< "$out"
    ! grep -E 'Ferramentas de sistema:.* cpu-x' <<< "$out"
  done
done
out="$(XDG_CURRENT_DESKTOP=Cinnamon bash "$ROOT/install.sh" --tools-only --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")"
grep -q 'plocate ripgrep' <<< "$out"
grep -q 'CPU-X via Flatpak' <<< "$out"
! grep -E 'Ferramentas de sistema:.* cpu-x' <<< "$out"
! bash "$ROOT/install.sh" --profile dev-fullstack --tools-only --dry-run >/dev/null 2>&1
! bash "$ROOT/install.sh" --optimize-ram --yes >/dev/null 2>&1
echo '[OK] catalogo, perfis e modo isolado'
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" XDG_STATE_HOME="$TMP/state" XDG_CONFIG_HOME="$TMP/config"
export PATH="$TMP/mock:$PATH" TEST_CALLS="$TMP/calls"
mkdir -p "$HOME" "$TMP/mock" "$XDG_CONFIG_HOME/autostart"
printf '[Desktop Entry]\nHidden=true\nExec=secret-argument\n' > "$XDG_CONFIG_HOME/autostart/test.desktop"
cat > "$TMP/mock/systemctl" <<'SH'
#!/usr/bin/env bash
case "$1" in
  show) if [[ "$2" == -p ]]; then echo 257; else echo 'ActiveState=active'; echo MemoryCurrent=10000000; fi ;;
  is-enabled) case "$2" in docker.service|docker.socket|cups.service|bluetooth.service) echo enabled ;; *) echo disabled; exit 1 ;; esac ;;
  disable|enable) echo "$*" >> "$TEST_CALLS" ;;
  *) : ;;
esac
SH
cat > "$TMP/mock/sudo" <<'SH'
#!/usr/bin/env bash
if [[ "$1" == -v ]]; then exit 0; fi
[[ "$1" == systemctl ]] || exit 1
"$@"
SH
for tool in systemd-analyze systemd-cgtop; do
  printf '#!/usr/bin/env bash\nexit 0\n' > "$TMP/mock/$tool"
done
chmod +x "$TMP/mock/"*
out="$(bash "$ROOT/install.sh" --diagnose-ram)"
grep -q 'MemAvailable' <<< "$out"
grep -q 'test.desktop.*Hidden=true' <<< "$out"
! grep -q secret-argument <<< "$out"
grep -q 'docker.service (enabled)' <<< "$out"
grep -q 'Timers do sistema' <<< "$out"
out="$(bash "$ROOT/install.sh" --optimize-ram --dry-run)"
grep -q 'SIMULACAO: nenhuma unidade alterada' <<< "$out"
[[ ! -e "$TEST_CALLS" && ! -e "$XDG_STATE_HOME" ]]
! bash "$ROOT/install.sh" --optimize-ram </dev/null >/dev/null 2>&1
[[ ! -e "$TEST_CALLS" ]]
echo '[OK] diagnostico e simulacao sem sudo, escrita ou argumentos de autostart'
# TTY simulado: escolha e confirmacao, backup e restauracao; nunca sudo real.
# Em runners root, teste somente leitura acima continua valido; script recusa root.
if [[ "$EUID" != 0 ]] && command -v script >/dev/null; then
  printf 'docker\nDESATIVAR\n' | script -qefc "bash '$ROOT/install.sh' --optimize-ram" /dev/null >/dev/null
  grep -Fxq 'disable docker.service docker.socket' "$TEST_CALLS"
  backup="$(find "$XDG_STATE_HOME" -name 'boot-docker-*.state' -print -quit)"
  [[ -n "$backup" && "$(stat -c %a "$backup")" == 600 ]]
  [[ "$(cat "$backup")" == $'docker\ndocker.service\ndocker.socket' ]]
  script -qefc "bash '$ROOT/scripts/diagnostico-ram.sh' restaurar '$backup'" /dev/null </dev/null >/dev/null
  grep -Fxq 'enable docker.service docker.socket' "$TEST_CALLS"
  printf 'docker\nNetworkManager.service\n' > "$TMP/invalid.state"
  if script -qefc "bash '$ROOT/scripts/diagnostico-ram.sh' restaurar '$TMP/invalid.state'" /dev/null </dev/null >/dev/null; then exit 1; fi
  [[ "$(wc -l < "$TEST_CALLS")" == 2 ]]
  echo '[OK] alteracao confirmada, backup privado, rollback e rejeicao de unidade essencial'
fi
