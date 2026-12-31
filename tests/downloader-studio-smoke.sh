#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/downloader-studio.sh"
source "$ROOT/lib/profile-policy.sh"
source "$ROOT/lib/platform.sh"
export XDG_CURRENT_DESKTOP=Cinnamon
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home" XDG_STATE_HOME="$TMP/state" XDG_CONFIG_HOME="$TMP/config"
mkdir -p "$HOME"
# Fedora 44 e a versao suportada pelo repositorio; sem simular outra distro real.
sed 's/45/44/g' "$ROOT/tests/fixtures/fedora-45.os-release" > "$TMP/fedora-44.os-release"

if [[ "$(uname -m)" == x86_64 ]]; then
  for fixture in lmde-7 mint-22.3 mint-27 debian-13 ubuntu-26.04 cachyos arch; do
    args=(--os-release "$ROOT/tests/fixtures/$fixture.os-release" --dry-run)
    out="$(bash "$ROOT/install.sh" "${args[@]}" --with-downloader-studio)"
    grep -Fq 'Video Downloader Studio: repositorio assinado' <<< "$out"
    grep -Fq 'Modulos solicitados: downloader-studio' <<< "$out"
    out="$(bash "$ROOT/install.sh" "${args[@]}" --with-all-tools)"
    grep -Fq 'Video Downloader Studio: repositorio assinado' <<< "$out"
    out="$(bash "$ROOT/install.sh" "${args[@]}")"
    ! grep -q 'Video Downloader Studio' <<< "$out"
    out="$(bash "$ROOT/install.sh" "${args[@]}" --downloader-studio-only)"
    grep -Fq 'Modo isolado: somente Video Downloader Studio' <<< "$out"
    grep -Fq 'Video Downloader Studio: repositorio assinado' <<< "$out"
    if grep -Eq 'Perfil:|Catalogo Developer:|Modulos solicitados:|Inicializacao manual:' <<< "$out"; then exit 1; fi
  done
  out="$(bash "$ROOT/install.sh" --downloader-studio-only --yes --dry-run --os-release "$TMP/fedora-44.os-release")"
  grep -Fq '(dnf, x86_64)' <<< "$out"
fi
# Nenhuma combinacao ambigua deve acionar outro modo ou perfil.
for mode in --detect --status --list-profiles --check-session --docker-only --warp-only \
    --virtualbox-only --tools-only --browsers-only --lean-startup --fix-window-buttons \
    --restore-desktop --diagnose-ram --optimize-ram --interactive \
    '--profile dev-fullstack' '--verify-profile dev-fullstack' '--xfce-taskbar status' '--xfce-magic-lamp status' \
    --with-downloader-studio --with-docker --with-docker-desktop --with-warp --with-all-tools \
    --with-node --with-nix --with-dotnet --with-dotnet11 --with-native-stack --with-ai \
    --with-virtualbox --with-system-tools --with-whatsie --with-windows-apps --with-windows-games \
    --with-vscode --with-vscode-flatpak --with-rider --with-theia --with-chrome --with-edge --with-firefox; do
  read -ra args <<< "$mode"
  for order in before after; do
    if [[ "$order" == before ]]; then
      result=(--downloader-studio-only "${args[@]}")
    else
      result=("${args[@]}" --downloader-studio-only)
    fi
    if bash "$ROOT/install.sh" "${result[@]}" --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release" >"$TMP/rejected" 2>&1; then exit 1; fi
    grep -Fq -- '--downloader-studio-only deve ser usado isoladamente' "$TMP/rejected"
  done
done
for fixture in opensuse fedora-45 debian-12 unknown; do
  if bash "$ROOT/install.sh" --downloader-studio-only --dry-run --os-release "$ROOT/tests/fixtures/$fixture.os-release" >/dev/null 2>&1; then exit 1; fi
done
if XDG_CURRENT_DESKTOP= XDG_SESSION_DESKTOP= DESKTOP_SESSION= bash "$ROOT/install.sh" --downloader-studio-only --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release" >/dev/null 2>&1; then exit 1; fi
[[ ! -e "$XDG_STATE_HOME" && ! -e "$XDG_CONFIG_HOME" ]]
# Teste do caminho real do dispatch, com copia temporaria e instalacao simulada.
# Nao executa sudo, apt, Pacman, DNF ou rede; verifica propagacao de falha.
if [[ "$EUID" != 0 ]]; then
  mkdir -p "$TMP/mock" "$TMP/repo"
  cp "$ROOT/install.sh" "$TMP/repo/"
  cp -R "$ROOT/lib" "$TMP/repo/"
  cat >> "$TMP/repo/lib/downloader-studio.sh" <<'MOCK'
studio_backend() { echo apt; }
studio_installed() { return 1; }
setup_downloader_studio() {
  [[ -z "$PROFILE" && "$PROFILE_AUTOMATIC" == 0 && "$DOWNLOADER_STUDIO_ONLY" == 1 ]] || return 99
  confirm "Studio mock?" || return 1
  printf '%s\n' studio >> "$TEST_STUDIO_MARKER"
  return "${TEST_STUDIO_FAIL:-0}"
}
MOCK
  printf '#!/usr/bin/env bash\nexit 98\n' > "$TMP/mock/sudo"
  chmod +x "$TMP/mock/sudo"
  export PATH="$TMP/mock:$PATH" TEST_STUDIO_MARKER="$TMP/studio-calls"
  bash "$TMP/repo/install.sh" --downloader-studio-only --yes
  [[ "$(cat "$TEST_STUDIO_MARKER")" == studio ]]
  [[ ! -e "$XDG_STATE_HOME" && ! -e "$XDG_CONFIG_HOME" ]]
  rc=0
  TEST_STUDIO_FAIL=42 bash "$TMP/repo/install.sh" --downloader-studio-only --yes || rc=$?
  [[ "$rc" == 42 && "$(wc -l < "$TEST_STUDIO_MARKER")" == 2 ]]
  [[ ! -e "$XDG_STATE_HOME" && ! -e "$XDG_CONFIG_HOME" ]]
fi

for mode in --detect --status --docker-only --warp-only; do
  if bash "$ROOT/install.sh" "$mode" --with-downloader-studio --dry-run >/dev/null 2>&1; then exit 1; fi
done
DISTRO_BACKEND=lmde DISTRO_VERSION=7 DESKTOP_KIND=cinnamon
[[ "$(studio_backend x86_64)" == apt ]]
! studio_backend aarch64
DISTRO_BACKEND=fedora DISTRO_VERSION=44
[[ "$(studio_backend x86_64)" == dnf ]]
DISTRO_BACKEND=zypper
! studio_backend x86_64
# Fingerprint is checked exactly, rejects the wrong signing key.
gpg() { printf 'pub:::::::::\nfpr:::::::::%s:\n' "$TEST_KEY"; }
TEST_KEY="$STUDIO_KEY_FINGERPRINT"
studio_verify_key mock mock
TEST_KEY=0000000000000000000000000000000000000000
! studio_verify_key mock mock
echo '[OK] Studio: plano opt-in/all-tools, compatibilidade, fingerprint, isolamento, conflitos e propagacao de falhas'
