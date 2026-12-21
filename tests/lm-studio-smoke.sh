#!/usr/bin/env bash
# Instala LM Studio apenas em diretorios temporarios com download simulado.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_DATA_HOME="$tmp/data" PATH="$tmp/bin:$PATH" FIXTURE="$tmp"
mkdir -p "$HOME" "$tmp/bin"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/lm-studio.sh"
package_install_optional() { [[ "$2" == libfuse2t64 ]]; }
has_package() { [[ "$1" == libfuse2t64 ]]; }
cat > "$tmp/bin/uname" <<'SH'
#!/usr/bin/env bash
echo x86_64
SH
cat > "$tmp/bin/dpkg-query" <<'SH'
#!/usr/bin/env bash
exit 1
SH
cat > "$tmp/bin/curl" <<'SH'
#!/usr/bin/env bash
while (($#)); do
  if [[ "$1" == -o ]]; then
    case "$2" in
      */page.html) cp "$FIXTURE/page" "$2" ;;
      */LM-Studio.AppImage) cp "$FIXTURE/image" "$2" ;;
      *) exit 1 ;;
    esac
    exit 0
  fi
  shift
done
exit 1
SH
chmod +x "$tmp/bin/"*
python3 - "$tmp" <<'PY'
import hashlib, json, pathlib, sys
p = pathlib.Path(sys.argv[1])
image = b'\x7fELFtest fixture'
(p / 'image').write_bytes(image)
data = {"linuxInstallerSha512ByArch": {"x64": {"appImageSha512": hashlib.sha512(image).hexdigest()}}}
(p / 'page').write_text(json.dumps(data).replace('"', '\\"'))
PY
DISTRO_BACKEND=debian
setup_lm_studio
target="$HOME/.local/opt/lm-studio/LM-Studio.AppImage"
desktop="$XDG_DATA_HOME/applications/linux-hybrid-lm-studio.desktop"
[[ -x "$target" && -f "$desktop" ]]
grep -Fq "$target" "$desktop"
setup_lm_studio
# Checksum incorreto nao pode deixar AppImage ou atalho instalados.
export HOME="$tmp/other-home" XDG_DATA_HOME="$tmp/other-data"
printf 'alterado' >> "$tmp/image"
if (setup_lm_studio) >/dev/null 2>&1; then
  echo '[ERRO] Checksum invalido aceito.' >&2; exit 1
fi
[[ ! -e "$HOME/.local/opt/lm-studio/LM-Studio.AppImage" ]]
[[ ! -e "$XDG_DATA_HOME/applications/linux-hybrid-lm-studio.desktop" ]]
echo '[OK] LM Studio: checksum, atalho, idempotencia e rejeicao de arquivo invalido'
