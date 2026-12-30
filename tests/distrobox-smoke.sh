#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
TEST_WORK="$work"
export HOME="$work/home" PATH="$work/mock:$PATH"
mkdir -p "$HOME" "$work/mock"
source "$ROOT/lib/dev.sh"
source "$ROOT/lib/profile-policy.sh"
info() { :; }
warn() { :; }
confirm() { :; }
# Nao executa comandos administrativos, rede ou motores.
sudo() { echo 'sudo indevido' >&2; exit 1; }
package_install_safe() { echo 'instalacao nativa indevida' >&2; exit 1; }
# Simula o upstream do tag fixado, com marcador para confirmar o instalador offline.
git() {
  if [[ "$1" == clone ]]; then
    local dst="${@: -1}"
    [[ "$*" == *'--branch 1.8.2.6'* && "$*" == *'https://github.com/89luca89/distrobox.git'* ]]
    echo clone >> "$TEST_WORK/log"
    mkdir -p "$dst"
    touch "$dst/distrobox-enter"
    cat > "$dst/install" <<'SH'
#!/bin/sh
set -eu
[ "$1" = --prefix ]
mkdir -p "$2/bin"
printf '#!/bin/sh\nprintf "distrobox: mock\\n"\n' > "$2/bin/distrobox"
cp "$2/bin/distrobox" "$2/bin/distrobox-enter"
chmod +x "$2/bin/"*
SH
  elif [[ "$1" == -C && "$3" == rev-parse ]]; then
    printf '%s\n' "${TEST_REVISION:-75eb465644f6d7278925c2d17107eea599532026}"
  else return 1; fi
}
# Nao depende do Distrobox instalado no runner.
command() {
  if [[ "$1" == -v && "$2" == distrobox ]]; then
    [[ -x "$HOME/.local/bin/distrobox" ]] && printf '%s\n' "$HOME/.local/bin/distrobox"
  else builtin command "$@"; fi
}
for flags in none all-tools native-stack docker; do
  if developer_packages "$flags" | grep -Eq '^(distrobox|podman|podman-docker)$'; then exit 1; fi
done
TEST_REVISION=wrong
if setup_distrobox; then exit 1; fi
[[ ! -e "$HOME/.local/opt/configs-linux-distrobox" ]]
unset TEST_REVISION
# Colisao com um helper existente nao sobrescreve nem publica o prefixo.
printf 'preservar\n' > "$HOME/.local/bin/distrobox-enter"
if setup_distrobox; then exit 1; fi
grep -Fxq preservar "$HOME/.local/bin/distrobox-enter"
[[ ! -e "$HOME/.local/opt/configs-linux-distrobox" ]]
rm "$HOME/.local/bin/distrobox-enter"
setup_distrobox
distrobox_installed
[[ -L "$HOME/.local/bin/distrobox" && -L "$HOME/.local/bin/distrobox-enter" ]]
setup_distrobox
[[ "$(grep -c clone "$work/log")" == 3 ]]
echo '[OK] Distrobox local: sem Podman, revisao fixada, colisao preservada e idempotencia'
