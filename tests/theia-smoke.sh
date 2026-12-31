#!/usr/bin/env bash
# Tests isolados: manifesto e AppImage simulados; nenhum download, sudo ou IDE iniciada.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/profile-policy.sh"
source "$ROOT/lib/dev.sh"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home" PATH=/usr/bin:/bin
mkdir -p "$HOME"
confirm() { return 0; }
uname() { if [[ "$*" == -m ]]; then printf '%s\n' "${MOCK_ARCH:-x86_64}"; else command uname "$@"; fi; }
# Simula cabeçalho ELF + AppImage tipo 2 sem executar o arquivo.
printf '\177ELF\002\001\001\000AI\002mock' > "$TMP/mock.AppImage"
manifest() {
  printf 'version: 1.78.100\nfiles:\n  - url: TheiaIDE.AppImage\n    sha512: ignored\npath: TheiaIDE.AppImage\nsha512: %s\n'     "$(python3 -c 'import base64, hashlib, sys; print(base64.b64encode(hashlib.sha512(open(sys.argv[1], "rb").read()).digest()).decode())' "$1")" > "$TMP/mock.yml"
}
manifest "$TMP/mock.AppImage"
theia_fetch() {
  case "$1" in
    https://download.eclipse.org/theia/ide/latest/linux/latest-linux.yml) cp "$TMP/mock.yml" "$2" ;;
    https://download.eclipse.org/theia/ide/latest/linux/TheiaIDE.AppImage) cp "$TMP/mock.AppImage" "$2" ;;
    *) return 1 ;;
  esac
}
setup_theia
theia_installed
[[ -x "$HOME/.local/opt/configs-linux-theia/TheiaIDE.AppImage" && -x "$HOME/.local/bin/theia" ]]
grep -Fq 'Name=Eclipse Theia IDE' "$HOME/.local/share/applications/configs-linux-theia.desktop"
grep -Fq 'APPIMAGE_EXTRACT_AND_RUN=1' "$HOME/.local/bin/theia"
[[ ! -e "$HOME/.config/autostart" ]]
(theia_fetch() { exit 99; }; setup_theia)
# Falta de atalho é instalação parcial, e um destino preexistente é preservado.
rm "$HOME/.local/share/applications/configs-linux-theia.desktop"
if theia_installed || setup_theia; then exit 1; fi
export HOME="$TMP/bad-home"
mkdir "$HOME"
cp "$TMP/mock.AppImage" "$TMP/valid"
printf corrupt >> "$TMP/mock.AppImage"
if setup_theia; then exit 1; fi
[[ ! -e "$HOME/.local/opt/configs-linux-theia" && ! -e "$HOME/.local/bin/theia" ]]
# Checksum correto mas formato inválido não vira executável.
printf 'not an appimage' > "$TMP/mock.AppImage"
manifest "$TMP/mock.AppImage"
if setup_theia; then exit 1; fi
[[ ! -e "$HOME/.local/opt/configs-linux-theia" ]]
cp "$TMP/valid" "$TMP/mock.AppImage"; manifest "$TMP/mock.AppImage"
if (MOCK_ARCH=aarch64; setup_theia); then exit 1; fi
# Plano e pacotes: inclui somente Java/Maven além da base, sem duplicar a stack nativa.
[[ "$(developer_packages theia | grep -Ec '^openjdk-21-jdk$|^maven$')" == 2 ]]
[[ "$(developer_packages theia,native-stack | grep -Ec '^openjdk-21-jdk$|^maven$')" == 2 ]]
if developer_packages none | grep -Eq '^openjdk|^maven$'; then exit 1; fi
if developer_packages theia | grep -Eq '^pipx$|^build-essential$'; then exit 1; fi
for profile in dev-fullstack; do
  out="$(XDG_CURRENT_DESKTOP=X-Cinnamon bash "$ROOT/install.sh" --profile "$profile" --with-theia --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")"
  grep -Fq 'Eclipse Theia: AppImage oficial' <<< "$out"
  grep -Fq 'Modulos solicitados: theia' <<< "$out"
  grep -Eq 'Catalogo Developer:.*openjdk-21-jdk.*maven' <<< "$out"
done
out="$(XDG_CURRENT_DESKTOP=X-Cinnamon bash "$ROOT/install.sh" --profile dev-fullstack --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")"
if grep -Fq 'Eclipse Theia: AppImage oficial' <<< "$out"; then exit 1; fi
if [[ "$(command uname -m)" == x86_64 ]]; then
  out="$(XDG_CURRENT_DESKTOP=X-Cinnamon bash "$ROOT/install.sh" --profile dev-fullstack --with-all-tools --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")"
  grep -Fq 'Modulos solicitados: all-tools,theia' <<< "$out"
  grep -Fq 'Eclipse Theia: AppImage oficial' <<< "$out"
fi
if bash "$ROOT/install.sh" --profile premium --with-theia --dry-run >/dev/null 2>&1; then exit 1; fi
if bash "$ROOT/install.sh" --status --with-theia >/dev/null 2>&1; then exit 1; fi
echo '[OK] Theia: modulo, Java, Maven, hash, formato, idempotencia, arquitetura e dry-run'
