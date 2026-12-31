#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/profile-policy.sh"
source "$ROOT/lib/windows-compat.sh"
source "$ROOT/lib/downloader-studio.sh"
source "$ROOT/lib/install-status.sh"
source "$ROOT/lib/core.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" XDG_STATE_HOME="$TMP/state" XDG_CONFIG_HOME="$TMP/config"
mkdir -p "$HOME"
if [[ "$(uname -m)" == x86_64 ]]; then
  for fixture in mint-22.3 mint-27 lmde-7 debian-13 ubuntu-26.04 fedora-45 cachyos arch opensuse; do
    args=(--dry-run --os-release "$ROOT/tests/fixtures/$fixture.os-release")
    for profile in dev-fullstack; do
      out="$(XDG_CURRENT_DESKTOP=Cinnamon bash "$ROOT/install.sh" --profile "$profile" --with-windows-apps "${args[@]}")"
      grep -Fq 'Windows apps: Wine e Winetricks' <<< "$out"
      grep -Fq 'com.usebottles.bottles' <<< "$out"
      if grep -Fq 'Windows games:' <<< "$out"; then exit 1; fi
    done
    out="$(XDG_CURRENT_DESKTOP=XFCE bash "$ROOT/install.sh" --profile dev-fullstack --with-windows-games "${args[@]}")"
    grep -Fq 'net.lutris.Lutris' <<< "$out"
    grep -Fq 'com.heroicgameslauncher.hgl' <<< "$out"
    if grep -Fq 'Windows apps:' <<< "$out"; then exit 1; fi
    out="$(XDG_CURRENT_DESKTOP=KDE bash "$ROOT/install.sh" --profile dev-fullstack --with-all-tools "${args[@]}")"
    grep -Fq 'Windows apps:' <<< "$out"
    if grep -Fq 'Windows games:' <<< "$out"; then exit 1; fi
    out="$(XDG_CURRENT_DESKTOP=KDE bash "$ROOT/install.sh" --profile dev-fullstack "${args[@]}")"
    if grep -Eq 'Windows (apps|games):' <<< "$out"; then exit 1; fi
  done
  out="$(XDG_CURRENT_DESKTOP=Cinnamon bash "$ROOT/install.sh" --profile dev-fullstack --with-warp --with-windows-apps --with-windows-games --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")"
  grep -Fq "Cloudflare WARP:" <<< "$out"
  grep -Fq "Windows apps:" <<< "$out"
  grep -Fq "Windows games:" <<< "$out"
fi
if XDG_CURRENT_DESKTOP= bash "$ROOT/install.sh" --profile dev-fullstack --with-windows-apps --dry-run >/dev/null 2>&1; then exit 1; fi
for mode in --status --detect --tools-only --docker-only --lean-startup --warp-only; do
  if bash "$ROOT/install.sh" "$mode" --with-windows-apps --dry-run >/dev/null 2>&1; then exit 1; fi
  if bash "$ROOT/install.sh" "$mode" --with-windows-games --dry-run >/dev/null 2>&1; then exit 1; fi
done
[[ ! -e "$XDG_STATE_HOME" && ! -e "$XDG_CONFIG_HOME" ]]
if profile_has all-tools windows-apps || profile_has legacy-v1 windows-games; then exit 1; fi
# Record newly requested extras without changing existing records.
if [[ "$(uname -m)" == x86_64 ]]; then
  DESKTOP_KIND=cinnamon
  WITH_ALL_TOOLS=1
  [[ ",$(install_status_requested_extras)," == *,windows-apps,* ]]
  unset WITH_ALL_TOOLS
fi
echo '[OK] dry-run, perfis, separacao clean/jogos e registros legados'

# Simula os gerenciadores sem baixar dependências ou executar Wine/Flatpak de verdade.
DESKTOP_KIND=cinnamon
windows_compat_supported() { return 0; }
package_family() { echo pacman; }
package_install_optional() { printf '%s\n' "$*" >> "$TMP/packages"; }
has_package() { [[ "$1" != "${MISSING_PACKAGE:-}" ]]; }
flatpak_flathub_exists() { [[ "$1" == "$REMOTE_SCOPE" ]]; }
flatpak() {
  local op="$1" scope="$2" id="${@: -1}"
  case "$op" in
    info) [[ -f "$TMP/$scope-$id" ]] ;;
    install)
      printf '%s\n' "$*" >> "$TMP/flatpak-calls"
      [[ "$id" != "${FAIL_APP:-}" ]] || return 1
      touch "$TMP/$scope-$id" ;;
    *) return 1 ;;
  esac
}
sudo() { [[ "$1" == flatpak ]] || return 1; shift; flatpak "$@"; }
REMOTE_SCOPE=--user
setup_windows_compat windows-apps
grep -Fxq 'Compatibilidade Windows wine winetricks' "$TMP/packages"
grep -Fxq 'install --user -y flathub com.usebottles.bottles' "$TMP/flatpak-calls"
setup_windows_compat windows-apps
[[ "$(wc -l < "$TMP/flatpak-calls")" == 1 ]]
# Aplicativo preexistente em outro escopo é preservado, e a falha de um não pula o próximo.
REMOTE_SCOPE=--system
FAIL_APP=net.lutris.Lutris
if setup_windows_compat windows-games; then exit 1; fi
grep -Fxq 'install --system -y flathub net.lutris.Lutris' "$TMP/flatpak-calls"
grep -Fxq 'install --system -y flathub com.heroicgameslauncher.hgl' "$TMP/flatpak-calls"
windows_compat_flatpak_installed com.heroicgameslauncher.hgl
unset FAIL_APP
setup_windows_compat windows-games
windows_compat_flatpak_installed net.lutris.Lutris
MISSING_PACKAGE=winetricks
if setup_windows_compat windows-apps; then exit 1; fi
[[ "$(grep -c 'com.usebottles.bottles' "$TMP/flatpak-calls")" == 1 ]]
echo '[OK] escopos Flatpak, idempotencia, falhas independentes e inventario nativo'
