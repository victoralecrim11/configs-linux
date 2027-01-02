#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TEST_DIR"' EXIT
export HOME="$TEST_DIR/home" XDG_STATE_HOME="$TEST_DIR/state" XDG_CONFIG_HOME="$TEST_DIR/config"
mkdir -p "$HOME"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/profile-policy.sh"
source "$ROOT/lib/isolated-dev.sh"
source "$ROOT/lib/dev.sh"
for fixture in mint-22.3 lmde-7 debian-13 ubuntu-26.04 fedora-45 cachyos arch opensuse; do
  for desktop in XFCE Cinnamon KDE; do
    export XDG_CURRENT_DESKTOP="$desktop"
    args=(--dry-run --os-release "$ROOT/tests/fixtures/$fixture.os-release")
    out="$(bash "$ROOT/install.sh" --profile dev-fullstack "${args[@]}")"
    grep -Fq 'Mise no HOME' <<< "$out"
    grep -Fq 'SDK .NET 10 LTS no HOME' <<< "$out"
    if grep -Eiq 'distrobox|Catalogo Developer:.*podman' <<< "$out"; then exit 1; fi
    if grep -Eq 'VirtualBox:|Docker Engine \+|Nix: instalador|SDK 10, .NET Runtime|PHP CLI, Composer|Ferramentas de sistema:|Ferramentas: Claude Code|DBeaver Community|ONLYOFFICE Desktop Editors|Whatsie \(' <<< "$out"; then echo "[ERRO] operação indevida"; exit 1; fi
    if grep -Eq 'Catalogo Developer:.*(distrobox|podman|openjdk|maven|pipx|build-essential)' <<< "$out"; then echo "[ERRO] operação indevida"; exit 1; fi
    out="$(bash "$ROOT/install.sh" --profile dev-fullstack --with-all-tools --with-nix "${args[@]}")"
    if grep -Eiq 'distrobox|Catalogo Developer:.*podman' <<< "$out"; then exit 1; fi
    for expected in 'Mise no HOME' 'Docker Engine + Docker CLI' 'Nix: instalador' 'VirtualBox:' '.NET SDK 10' 'PHP CLI, Composer' 'Ferramentas de sistema:' 'Ferramentas: Claude Code' 'DBeaver Community (io.dbeaver.DBeaverCommunity' 'ONLYOFFICE Desktop Editors (org.onlyoffice.desktopeditors' 'Whatsie ('; do
      grep -Fq "$expected" <<< "$out"
    done
  done
done
# Opt-in DBeaver: plano, registro unico, headless all-tools e conflitos.
args=(--dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")
out="$(XDG_CURRENT_DESKTOP=Cinnamon bash "$ROOT/install.sh" --with-dbeaver "${args[@]}")"
grep -Fq 'DBeaver Community (io.dbeaver.DBeaverCommunity' <<< "$out"
grep -Fq 'Modulos solicitados: dbeaver.' <<< "$out"
out="$(XDG_CURRENT_DESKTOP=Cinnamon bash "$ROOT/install.sh" --with-dbeaver --with-all-tools "${args[@]}")"
[[ "$(grep -c 'DBeaver Community (' <<< "$out")" == 1 ]]
out="$(XDG_CURRENT_DESKTOP= XDG_SESSION_DESKTOP= DESKTOP_SESSION= bash "$ROOT/install.sh" --with-all-tools "${args[@]}")"
if grep -Eq 'DBeaver Community \(|ONLYOFFICE Desktop Editors \(' <<< "$out"; then exit 1; fi
# ONLYOFFICE explicito, registro unico e rejeicao antes de qualquer operacao.
out="$(XDG_CURRENT_DESKTOP=Cinnamon bash "$ROOT/install.sh" --with-onlyoffice "${args[@]}")"
grep -Fq 'ONLYOFFICE Desktop Editors (org.onlyoffice.desktopeditors' <<< "$out"
grep -Fq 'Modulos solicitados: onlyoffice.' <<< "$out"
out="$(XDG_CURRENT_DESKTOP=Cinnamon bash "$ROOT/install.sh" --with-onlyoffice --with-all-tools "${args[@]}")"
[[ "$(grep -c 'ONLYOFFICE Desktop Editors (' <<< "$out")" == 1 ]]
for mode in --status --detect --list-tools --tools-only --docker-only --lean-startup --virtualbox-only --warp-only --downloader-studio-only; do
  if bash "$ROOT/install.sh" "$mode" --with-dbeaver "${args[@]}" >/dev/null 2>&1; then exit 1; fi
  if bash "$ROOT/install.sh" "$mode" --with-onlyoffice "${args[@]}" >/dev/null 2>&1; then exit 1; fi
done
for mode in --status --detect --tools-only --docker-only --lean-startup --virtualbox-only; do
  if bash "$ROOT/install.sh" "$mode" --with-nix --dry-run >/dev/null 2>&1; then echo "[ERRO] operação indevida"; exit 1; fi
done
if bash "$ROOT/install.sh" --profile premium --with-nix --dry-run >/dev/null 2>&1; then echo "[ERRO] operação indevida"; exit 1; fi
[[ ! -e "$XDG_STATE_HOME" && ! -e "$XDG_CONFIG_HOME" ]]
# Verify installer calls with mock download and official arguments. Nix is
# simulated via function replacement; no root/global path writes.
YES=1
download_manager_installer() {
  printf '%s\n' "$1" >> "$TEST_DIR/downloads"
  case "$1" in
    https://mise.run) cat > "$2" <<'SH'
mkdir -p "$(dirname "$MISE_INSTALL_PATH")"
printf '#!/bin/sh\necho mise-mock\n' > "$MISE_INSTALL_PATH"
chmod +x "$MISE_INSTALL_PATH"
SH
      ;;
    https://channels.nixos.org/nix-latest/nix-installer) cat > "$2" <<'SH'
printf '%s\n' "$*" > "$HOME/nix-args"
mkdir -p "$HOME/.nix-profile/bin"
printf '#!/bin/sh\necho nix-mock\n' > "$HOME/.nix-profile/bin/nix"
chmod +x "$HOME/.nix-profile/bin/nix"
SH
      ;;
    https://dot.net/v1/dotnet-install.sh) cat > "$2" <<'SH'
printf '%s\n' "$*" > "$HOME/dotnet-args"
mkdir -p "$HOME/.dotnet"
case "$*" in *'--channel 11.0'*) touch "$HOME/.dotnet/11";; esac
cat > "$HOME/.dotnet/dotnet" <<'MOCK'
#!/bin/sh
case "$1" in
  --list-sdks) printf '10.0.100 [mock]\n'; if [ -f "$HOME/.dotnet/11" ]; then printf '11.0.100 [mock]\n'; fi ;;
  --list-runtimes) printf 'Microsoft.NETCore.App 10.0.0 [mock]\nMicrosoft.AspNetCore.App 10.0.0 [mock]\n'; if [ -f "$HOME/.dotnet/11" ]; then printf 'Microsoft.NETCore.App 11.0.0 [mock]\nMicrosoft.AspNetCore.App 11.0.0 [mock]\n'; fi ;;
  *) exit 1 ;;
esac
MOCK
chmod +x "$HOME/.dotnet/dotnet"
SH
      ;;
    *) return 1 ;;
  esac
}
# Ignore installed system commands when simulating a virgin user.
mise_executable() { [[ -x "$HOME/.local/bin/mise" ]] && printf '%s\n' "$HOME/.local/bin/mise"; }
nix_executable() { [[ -x "$HOME/.nix-profile/bin/nix" ]] && printf '%s\n' "$HOME/.nix-profile/bin/nix"; }
setup_mise
setup_mise
mise_installed
[[ "$(grep -c 'https://mise.run' "$TEST_DIR/downloads")" == 1 ]]
[[ ! -e "$HOME/.bashrc" && ! -e "$HOME/.zshrc" ]]
# On hosts with /nix already present, do not invoke the mock installer; verify
# the safety refusal instead. This is also the behavior for partial installs.
nix_host_supported() { return 0; }
if [[ -e /nix || -L /nix ]]; then
  if setup_nix; then echo "[ERRO] operação indevida"; exit 1; fi
else
  setup_nix; setup_nix; nix_installed
  grep -Fxq 'install --enable-flakes --no-confirm' "$HOME/nix-args"
  [[ "$(grep -c 'nix-installer' "$TEST_DIR/downloads")" == 1 ]]
fi
# Simulate an incompatible system SDK even on a hosted runner that has .NET.
dotnet() { return 1; }
# The host may already have SDK 10/11; isolate resolution for deterministic tests.
dotnet_user_executable() {
  if dotnet_sdk_available "${1:-10}" "$HOME/.dotnet/dotnet"; then
    printf '%s\n' "$HOME/.dotnet/dotnet"
  else return 1; fi
}
setup_dotnet_user
setup_dotnet_user
dotnet_user_installed
grep -Fq -- '--channel 10.0 --quality GA --install-dir' "$HOME/dotnet-args"
grep -Fq -- '--no-path' "$HOME/dotnet-args"
[[ "$(grep -c 'dot.net/v1/dotnet-install.sh' "$TEST_DIR/downloads")" == 1 ]]
setup_dotnet_user 11
setup_dotnet_user 11
dotnet_user_installed 11
grep -Fq -- '--channel 11.0 --quality GA' "$HOME/dotnet-args"
[[ "$(grep -c 'dot.net/v1/dotnet-install.sh' "$TEST_DIR/downloads")" == 2 ]]
out="$(bash "$ROOT/install.sh" --profile dev-fullstack --with-dotnet11 --dry-run)"
grep -Fq 'SDK .NET 11 STS no HOME' <<< "$out"
[[ ! -e "$HOME/.bashrc" && ! -e "$HOME/.zshrc" ]]
# Optional modules can fail without aborting unrelated tools (caller warns).
rm "$HOME/.local/bin/mise"
download_manager_installer() { return 1; }
if setup_mise; then echo "[ERRO] operação indevida"; exit 1; fi
echo '[OK] clean e modulos em oito backends, escopo, dry-run, instaladores e idempotencia'
