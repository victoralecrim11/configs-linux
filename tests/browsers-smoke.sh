#!/usr/bin/env bash
# Testes sem acesso de rede, Flatpak real, sudo real ou alteracoes no HOME.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
for distro in mint-27 lmde-7 debian-13 cachyos fedora-45 opensuse; do
  plan="$(bash install.sh --browsers-only --with-chrome --with-edge --with-firefox --dry-run --os-release "tests/fixtures/$distro.os-release")"
  for id in com.google.Chrome com.microsoft.Edge org.mozilla.firefox 'somente Flatpak'; do grep -Fq "$id" <<<"$plan"; done
  ! grep -Eq 'google-chrome-stable|microsoft-edge-stable' <<<"$plan"
done
! bash install.sh --browsers-only --dry-run >/dev/null 2>&1
! bash install.sh --profile premium --with-edge --dry-run >/dev/null 2>&1
! bash install.sh --docker-only --with-firefox --dry-run >/dev/null 2>&1
! bash install.sh --status --with-firefox --dry-run >/dev/null 2>&1
! bash install.sh --browsers-only --with-chrome --detect --dry-run >/dev/null 2>&1
! bash install.sh --with-vscode --with-vscode-flatpak --dry-run >/dev/null 2>&1
! bash install.sh --browsers-only --with-firefox --with-vscode-flatpak --dry-run >/dev/null 2>&1
plan="$(XDG_CURRENT_DESKTOP=Cinnamon bash install.sh --with-all-tools --with-vscode-flatpak --with-firefox --dry-run --os-release tests/fixtures/lmde-7.os-release)"
grep -Fq 'com.visualstudio.code' <<<"$plan"
! grep -Fq 'VS Code nativo (opcional)' <<<"$plan"

source lib/browsers.sh
source lib/flatpak-discover.sh
source lib/profile-policy.sh
source lib/install-status.sh
WITH_CHROME=1 WITH_EDGE=1 WITH_FIREFOX=1 WITH_VSCODE_FLATPAK=1
[[ "$(install_status_requested_extras)" == vscode-flatpak,chrome-flatpak,edge-flatpak,firefox-flatpak ]]
[[ "$(install_status_extras chrome,edge)" == $'google-chrome-stable\nmicrosoft-edge-stable' ]]
[[ -z "$(install_status_extras chrome-flatpak,edge-flatpak,firefox-flatpak,vscode-flatpak)" ]]
[[ "$(profile_flatpak_ids chrome-flatpak,edge-flatpak,firefox-flatpak,vscode-flatpak)" == $'com.google.Chrome\ncom.microsoft.Edge\norg.mozilla.firefox\ncom.visualstudio.code' ]]
DESKTOP_KIND=cinnamon
! profile_has all-tools,vscode-flatpak vscode
profile_has all-tools vscode
profile_has all-tools,vscode-flatpak vscode-flatpak

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
mkdir -p "$TMP/bin" "$TMP/home"
export HOME="$TMP/home" PATH="$TMP/bin:$PATH"
export MOCK_DIR="$TMP" TEST_LOG="$TMP/calls"
: > "$TEST_LOG"
cat > "$TMP/flatpak" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$TEST_LOG"
case "$1" in
  remotes) [[ ! -f "$MOCK_DIR/$2-remote" ]] || echo flathub ;;
  remote-add)
    [[ "$*" == 'remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo' ]] || exit 2
    touch "$MOCK_DIR/--user-remote" ;;
  info) [[ -f "$MOCK_DIR/$2-$3" ]] ;;
  install)
    [[ "$3 $4" == '-y flathub' ]] || exit 2
    [[ "$5" != "${TEST_FAIL_APP:-}" ]] || exit 1
    [[ "$5" == "${TEST_NO_APP:-}" ]] || touch "$MOCK_DIR/$2-$5" ;;
  *) exit 2 ;;
esac
MOCK
chmod +x "$TMP/flatpak"
info() { :; }
warn() { echo "$*" >&2; }
package_install_optional() {
  [[ "$*" == 'Motor Flatpak flatpak' ]] || return 2
  echo bootstrap >> "$TEST_LOG"
  cp "$TMP/flatpak" "$TMP/bin/flatpak"
}
# Simula ausencia do binario sem depender do runner.
command() {
  if [[ "$*" == '-v flatpak' ]]; then [[ -x "$TMP/bin/flatpak" ]]; else builtin command "$@"; fi
}
sudo() { [[ "$1" == flatpak ]] || return 2; echo sudo >> "$TEST_LOG"; "$@"; }
# Candidato nativo existente nao pode impedir instalacao Flatpak nem ser removido.
has_package() { return 0; }
setup_requested_browsers
[[ -f "$TMP/--user-com.google.Chrome" && -f "$TMP/--user-com.microsoft.Edge" && -f "$TMP/--user-org.mozilla.firefox" ]]
[[ "$(grep -c '^bootstrap$' "$TEST_LOG")" == 1 ]]
[[ "$(grep -c '^remote-add ' "$TEST_LOG")" == 1 ]]
[[ "$(grep -c '^install ' "$TEST_LOG")" == 3 ]]
setup_requested_browsers
[[ "$(grep -c '^install ' "$TEST_LOG")" == 3 ]]
! grep -q '^sudo$' "$TEST_LOG"
# Remoto do sistema existente: nao cria duplicata e nao reinstala app ja presente.
rm "$TMP/--user-remote" "$TMP/--user-com.google.Chrome"
touch "$TMP/--system-remote"
setup_requested_browsers
[[ -f "$TMP/--system-com.google.Chrome" && ! -f "$TMP/--user-remote" ]]
[[ "$(grep -c '^sudo$' "$TEST_LOG")" == 1 ]]
# Falha sem fallback nativo: instala os outros apps e retorna erro.
rm "$TMP/--system-com.google.Chrome" "$TMP/--user-com.microsoft.Edge" "$TMP/--user-org.mozilla.firefox"
TEST_FAIL_APP=com.google.Chrome setup_requested_browsers && exit 1
[[ ! -f "$TMP/--system-com.google.Chrome" && -f "$TMP/--system-com.microsoft.Edge" && -f "$TMP/--system-org.mozilla.firefox" ]]
TEST_NO_APP=com.visualstudio.code flatpak_install_app com.visualstudio.code && exit 1
flatpak_install_app com.visualstudio.code
flatpak_app_installed com.visualstudio.code
flatpak_install_app io.github.thetumultuousunicornofdarkness.cpu-x
flatpak_app_installed io.github.thetumultuousunicornofdarkness.cpu-x
[[ -z "$(find "$HOME" -mindepth 1 -print -quit)" ]]
echo '[OK] navegadores Flatpak em seis distros: bootstrap minimo, escopo, idempotencia, falhas, inventario e alternativa VS Code'
