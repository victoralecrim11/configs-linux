#!/usr/bin/env bash
# Teste isolado da integracao Flatpak/Discover: nao usa APT ou Flatpak reais.
set -Eeuo pipefail
export XDG_CURRENT_DESKTOP=KDE
DESKTOP_KIND=kde
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home"
export TEST_USER_REMOTE="$TMP/user-flathub"
export TEST_SYSTEM_REMOTE="$TMP/system-flathub"
export TEST_LOG="$TMP/flatpak-calls.log"
export TEST_USER_APP="$TMP/user-whatsie" TEST_SYSTEM_APP="$TMP/system-whatsie"
export PATH="$TMP/mock:$PATH"
mkdir -p "$HOME" "$TMP/mock"
: > "$TEST_LOG"
cat > "$TMP/mock/flatpak" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$TEST_LOG"
case "$*" in
  'remotes --user --columns=name')
    [[ ! -f "$TEST_USER_REMOTE" ]] || printf 'flathub\n'
    ;;
  'remotes --system --columns=name')
    [[ ! -f "$TEST_SYSTEM_REMOTE" ]] || printf 'flathub\n'
    ;;
  'remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo')
    touch "$TEST_USER_REMOTE"
    ;;
  'info --user com.ktechpit.whatsie') [[ -f "$TEST_USER_APP" ]] ;;
  'info --system com.ktechpit.whatsie') [[ -f "$TEST_SYSTEM_APP" ]] ;;
  'install --user -y flathub com.ktechpit.whatsie')
    [[ "${TEST_FAIL_INSTALL:-}" != 1 ]] || exit 1
    [[ "${TEST_NO_APP:-}" == 1 ]] || touch "$TEST_USER_APP"
    ;;
  'install --system -y flathub com.ktechpit.whatsie')
    [[ "${TEST_FAIL_INSTALL:-}" != 1 ]] || exit 1
    [[ "${TEST_NO_APP:-}" == 1 ]] || touch "$TEST_SYSTEM_APP"
    ;;
  *) echo "Chamada Flatpak inesperada: $*" >&2; exit 2 ;;
esac
SH
chmod +x "$TMP/mock/flatpak"
source "$ROOT/lib/flatpak-discover.sh"
info() { :; }
warn() { echo "$*" >&2; }
die() { echo "$*" >&2; exit 1; }
require_cmd() { command -v "$1" >/dev/null 2>&1; }
package_install_optional() {
  if [[ "${DISTRO_BACKEND:-}" == lmde || "${DISTRO_BACKEND:-}" == mint ]]; then
    [[ "$1" == "Flatpak e Gerenciador de Aplicativos do Mint" && "$#" -eq 3 && "$2" == flatpak && "$3" == mintinstall ]]
    return
  fi
  if [[ "${DISTRO_BACKEND:-}" == cachyos ]]; then
    [[ "$1" == "Flatpak e CachyOS Package Installer" && "$#" -eq 3 && "$2" == flatpak && "$3" == cachyos-packageinstaller ]]
    return
  fi
  [[ "$1" == "Flatpak e Discover" && "$#" -eq 5 ]] || return 1
  [[ "$2" == flatpak && "$3" == plasma-discover &&
     "$4" == plasma-discover-backend-flatpak && "$5" == kde-config-flatpak ]]
}
has_package() {
  [[ "$1" != "${TEST_MISSING_PACKAGE:-}" ]]
}
setup_flatpak_discover
[[ -f "$TEST_USER_REMOTE" ]]
[[ "$(grep -c '^remote-add ' "$TEST_LOG")" -eq 1 ]]
setup_flatpak_discover
[[ "$(grep -c '^remote-add ' "$TEST_LOG")" -eq 1 ]]
echo '[OK] Flatpak: instalacao idempotente no escopo usuario'

rm -f -- "$TEST_USER_REMOTE"
touch "$TEST_SYSTEM_REMOTE"
setup_flatpak_discover
[[ ! -f "$TEST_USER_REMOTE" ]]
[[ "$(grep -c '^remote-add ' "$TEST_LOG")" -eq 1 ]]
echo '[OK] Flatpak: remoto de sistema ja existente nao duplicado'

out="$(export TEST_MISSING_PACKAGE=kde-config-flatpak; setup_flatpak_discover 2>&1)"
grep -q 'pacote ausente: kde-config-flatpak' <<< "$out"
echo '[OK] Flatpak: pacote faltante reportado sem bloquear demais recursos'

out="$(bash "$ROOT/install.sh" --profile full --with-visual-presets --dry-run \
  --os-release "$ROOT/tests/fixtures/debian-13.os-release")"
grep -q 'Flatpak, Discover e Flathub' <<< "$out"
grep -q 'Presets opcionais KDE' <<< "$out"
grep -q 'somente registra, nao aplica' <<< "$out"
if bash "$ROOT/install.sh" --profile dev --with-visual-presets --dry-run \
  --os-release "$ROOT/tests/fixtures/debian-13.os-release" >/dev/null 2>&1; then
  echo '[ERRO] Presets visuais foram aceitos no perfil dev.' >&2; exit 1
fi
echo '[OK] presets visuais disponiveis apenas via opt-in Premium/Full'

DISTRO_BACKEND=cachyos
setup_flatpak_discover
[[ "$(grep -c '^remote-add ' "$TEST_LOG")" -eq 1 ]]
out="$(export TEST_MISSING_PACKAGE=cachyos-packageinstaller; setup_flatpak_discover 2>&1)"
grep -q 'pacote ausente: cachyos-packageinstaller' <<< "$out"
echo "[OK] CachyOS: loja nativa e remoto existente preservado"

# Ambos os backends Cinnamon devem usar mintinstall, nunca Discover.
DESKTOP_KIND=cinnamon
for DISTRO_BACKEND in lmde mint; do
  setup_flatpak_discover
  [[ "$(grep -c '^remote-add ' "$TEST_LOG")" -eq 1 ]]
  out="$(export TEST_MISSING_PACKAGE=mintinstall; setup_flatpak_discover 2>&1)"
  grep -q 'pacote ausente: mintinstall' <<< "$out"
  echo "[OK] $DISTRO_BACKEND: loja Mint e remoto existente preservado"
done

# Whatsie: usar remoto existente, nao iniciar app, nao duplicar instalacao.
sudo() { [[ "$1" == flatpak ]] || return 2; "$@"; }
touch "$TEST_USER_REMOTE" "$TEST_SYSTEM_REMOTE"
setup_whatsie
[[ -f "$TEST_USER_APP" && ! -f "$TEST_SYSTEM_APP" ]]
grep -Fxq 'install --user -y flathub com.ktechpit.whatsie' "$TEST_LOG"
setup_whatsie
[[ "$(grep -c '^install ' "$TEST_LOG")" == 1 ]]
rm -f "$TEST_USER_REMOTE" "$TEST_USER_APP"
setup_whatsie
[[ -f "$TEST_SYSTEM_APP" ]]
grep -Fxq 'install --system -y flathub com.ktechpit.whatsie' "$TEST_LOG"
touch "$TEST_USER_REMOTE"
setup_whatsie
[[ "$(grep -c '^install ' "$TEST_LOG")" == 2 ]]
rm -f "$TEST_SYSTEM_APP" "$TEST_USER_REMOTE" "$TEST_SYSTEM_REMOTE"
! setup_whatsie
[[ "$(grep -c '^install ' "$TEST_LOG")" == 2 ]]
touch "$TEST_USER_REMOTE"
TEST_FAIL_INSTALL=1 setup_whatsie && exit 1
TEST_NO_APP=1 setup_whatsie && exit 1
DESKTOP_KIND=other
count="$(wc -l < "$TEST_LOG")"
setup_whatsie
[[ "$(wc -l < "$TEST_LOG")" == "$count" ]]
for profile in premium dev-fullstack full; do
  out="$(XDG_CURRENT_DESKTOP=Cinnamon bash "$ROOT/install.sh" --profile "$profile" --with-whatsie --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")"
  grep -q 'Whatsie (com.ktechpit.whatsie, Flathub)' <<< "$out"
done
out="$(env -u XDG_CURRENT_DESKTOP bash "$ROOT/install.sh" --profile full --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")"
! grep -q 'Whatsie' <<< "$out"
echo '[OK] Whatsie: escopos, idempotencia, falhas, desktop e dry-run'
