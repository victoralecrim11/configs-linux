#!/usr/bin/env bash
# Sem acesso a rede, sudo real ou ao desktop do usuario.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
fixture="$ROOT/tests/fixtures/lmde-7.os-release"
args=(--dry-run --os-release "$fixture")
for profile in dev-fullstack dev; do
  for extra in '' --yes --interactive; do
    flags=()
    [[ -z "$extra" ]] || flags+=("$extra")
    out="$(bash "$ROOT/install.sh" --profile "$profile" "${args[@]}" "${flags[@]}" </dev/null)"
    if [[ "$extra" == --interactive ]]; then
      grep -Fq 'Confirmacoes do perfil: interativas.' <<< "$out"
    else
      grep -Fq 'Confirmacoes do perfil: automaticas' <<< "$out"
    fi
    grep -Fq 'SIMULACAO: nenhuma alteracao sera aplicada.' <<< "$out"
  done
done
# Default is identical to explicit selection; retired names are rejected.
out="$(bash "$ROOT/install.sh" "${args[@]}" </dev/null)"
grep -Fq 'Perfil: dev-fullstack' <<< "$out"
for retired in premium full visual; do
  if bash "$ROOT/install.sh" --profile "$retired" "${args[@]}" >/dev/null 2>&1; then
    echo "[ERRO] Perfil aposentado aceito: $retired"; exit 1
  fi
  if bash "$ROOT/install.sh" --verify-profile "$retired" >/dev/null 2>&1; then
    echo "[ERRO] Verificacao de perfil aposentado aceita: $retired"; exit 1
  fi
done
for mode in --tools-only --virtualbox-only --docker-only '--browsers-only --with-chrome'; do
  read -ra flags <<< "$mode"
  out="$(bash "$ROOT/install.sh" "${flags[@]}" "${args[@]}")"
  ! grep -Fq 'Confirmacoes do perfil: automaticas' <<< "$out"
  if bash "$ROOT/install.sh" "${flags[@]}" "${args[@]}" --interactive >/dev/null 2>&1; then
    echo '[ERRO] --interactive aceito em modo isolado.'; exit 1
  fi
done
if bash "$ROOT/install.sh" --profile dev-fullstack "${args[@]}" --yes --interactive >/dev/null 2>&1; then
  echo '[ERRO] flags conflitantes aceitas.'; exit 1
fi
source "$ROOT/lib/core.sh"
source "$ROOT/lib/pacman.sh"
source "$ROOT/lib/docker.sh"
PROFILE_AUTOMATIC=1
YES=1
out="$(confirm 'Etapa de instalacao' </dev/null)"
grep -Fq 'Confirmado pelo perfil selecionado' <<< "$out"
PROFILE_AUTOMATIC=0
YES=1
out="$(confirm 'Etapa isolada' </dev/null)"
grep -Fq 'Confirmado por --yes' <<< "$out"
YES=0
if (confirm 'Etapa sem autorizacao' </dev/null) >/dev/null 2>&1; then
  echo '[ERRO] confirmacao interativa passou sem terminal.'; exit 1
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
sudo() {
  printf '%s\n' "$*" >> "$tmp/calls"
  if [[ " $* " == *' --assumeno '* ]]; then
    if [[ "${REMOVE_TEST:-0}" == 1 ]]; then printf 'Removing:\n'; fi
    printf 'Transaction Summary\n'
    return 1
  fi
}
apt-get() {
  [[ "$1" == --simulate ]] || return 99
  if [[ "${REMOVE_TEST:-0}" == 1 ]]; then printf 'Remv existente\n'; fi
}
package_pick() { printf '%s\n' "$1"; }
package_native_installed() { return 1; }
DISTRO_BACKEND=lmde
DISTRO_NAME=LMDE
APT_UPDATED=1
PROFILE_AUTOMATIC=1
apt_install_safe Teste exemplo
profile_dpkg_install -i teste.deb
grep -Fxq 'env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l apt-get -o Dpkg::Options::=--force-confold install --no-remove -y exemplo' "$tmp/calls"
grep -Fxq 'env DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=l dpkg --force-confold -i teste.deb' "$tmp/calls"
: > "$tmp/calls"
if (REMOVE_TEST=1; apt_install_safe Teste exemplo) >/dev/null 2>&1; then
  echo '[ERRO] APT automatico permitiu remover pacote.'; exit 1
fi
[[ ! -s "$tmp/calls" ]]
PROFILE_AUTOMATIC=0
apt_install_safe Teste exemplo
grep -Fxq 'apt-get install --no-remove -y exemplo' "$tmp/calls"
PROFILE_AUTOMATIC=1
DISTRO_BACKEND=fedora
: > "$tmp/calls"
rpm_install_safe Teste exemplo
grep -Fxq 'dnf --assumeno install exemplo' "$tmp/calls"
grep -Fxq 'dnf -y install exemplo' "$tmp/calls"
: > "$tmp/calls"
if (REMOVE_TEST=1; rpm_install_safe Teste exemplo) >/dev/null 2>&1; then
  echo '[ERRO] DNF automatico permitiu remover pacote.'; exit 1
fi
[[ "$(wc -l < "$tmp/calls")" -eq 1 ]]
DISTRO_BACKEND=zypper
: > "$tmp/calls"
rpm_install_safe Teste exemplo
grep -Fxq 'zypper --non-interactive install --dry-run --no-recommends exemplo' "$tmp/calls"
grep -Fxq 'zypper --non-interactive install --no-recommends exemplo' "$tmp/calls"
# Pacman/AUR nao podem receber --noconfirm implicitamente.
DISTRO_BACKEND=cachyos
pacman() { [[ "$1" == -Si ]]; }
: > "$tmp/calls"
pacman_install_safe Teste exemplo
grep -Fxq 'pacman -Syu --needed exemplo' "$tmp/calls"
! grep -q -- '--noconfirm' "$tmp/calls"
echo '[OK] Perfis automaticos/aliases, modo interativo, escopo, debconf, simulacoes e seguranca Pacman'
