#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" XDG_STATE_HOME="$TMP/state" XDG_CONFIG_HOME="$TMP/config"
export XDG_CURRENT_DESKTOP=Cinnamon
mkdir -p "$HOME"
source "$ROOT/lib/only-tools.sh"
fixture="$ROOT/tests/fixtures/lmde-7.os-release"
list="$(bash "$ROOT/install.sh" --list-tools)"
count=0
while IFS='|' read -r name kind target; do
  grep -Fq -- "--$name-only" <<< "$list"
  if [[ "$name" == downloader-studio && "$(uname -m)" != x86_64 ]]; then continue; fi
  out="$(bash "$ROOT/install.sh" --install-only "$name" --dry-run --os-release "$fixture")"
  grep -Fq "Modo isolado: $name" <<< "$out"
  grep -Fq "$target" <<< "$out"
  if grep -Eq 'Perfil:|Catalogo Developer:|Modulos solicitados:|Inicializacao manual:' <<< "$out"; then exit 1; fi
  case "$name" in docker|virtualbox|warp|downloader-studio) ;; *)
    out="$(bash "$ROOT/install.sh" "--$name-only" --yes --dry-run --os-release "$fixture")"
    grep -Fq "Modo isolado: $name" <<< "$out" ;;
  esac
  count=$((count+1))
done < <(only_catalog)
[[ "$count" -ge 85 ]]
for pair in 'github-cli gh' 'python3 python' 'nodejs node' 'dotnet-home dotnet10' 'antigravity-ide antigravity'; do
  read -r alias name <<< "$pair"
  out="$(bash "$ROOT/install.sh" "--$alias-only" --dry-run --os-release "$fixture")"
  grep -Fq "Modo isolado: $name" <<< "$out"
done
for conflict in '--profile dev-fullstack' --status --detect --list-tools --interactive --restore-desktop \
    --browsers-only --with-all-tools --with-ai --with-chrome --with-vscode --with-docker-desktop --with-dbeaver --with-onlyoffice; do
  read -ra args <<< "$conflict"
  if bash "$ROOT/install.sh" --vscode-only "${args[@]}" --dry-run >/dev/null 2>&1; then exit 1; fi
  if bash "$ROOT/install.sh" "${args[@]}" --vscode-only --dry-run >/dev/null 2>&1; then exit 1; fi
done
for args in '--install-only' '--install-only unknown' '--unknown-only' '--install-only all-tools' '--docker-only --status' '--browsers-only --tools-only' '--virtualbox-only --with-node'; do
  read -ra words <<< "$args"
  if bash "$ROOT/install.sh" "${words[@]}" --dry-run >/dev/null 2>&1; then exit 1; fi
done
# O lote preserva a ordem, mistura as duas sintaxes e aceita nomes legados.
plan() {
  bash "$ROOT/install.sh" "$@" --dry-run --os-release "$fixture"
}
out="$(plan --obsidian-only --ai-only --dotnet-only --rider-only --yes)"
grep -Fxq '[INFO] Ferramentas selecionadas (4): obsidian ai dotnet rider' <<< "$out"
[[ "$(grep -c 'Modo isolado:' <<< "$out")" == 4 ]]
if grep -Eq 'Perfil:|Catalogo Developer:|Modulos solicitados:|Inicializacao manual:' <<< "$out"; then exit 1; fi
out="$(plan --dbeaver-only --obsidian-only)"
grep -Fxq '[INFO] Ferramentas selecionadas (2): dbeaver obsidian' <<< "$out"
grep -Fq 'io.dbeaver.DBeaverCommunity' <<< "$out"
out="$(plan --onlyoffice-only --install-only onlyoffice --dbeaver-only)"
grep -Fxq '[INFO] Ferramentas selecionadas (2): onlyoffice dbeaver' <<< "$out"
grep -Fq 'org.onlyoffice.desktopeditors' <<< "$out"
out="$(plan --install-only github-cli --gh-only --install-only obsidian --obsidian-only --rider-only)"
grep -Fxq '[INFO] Ferramentas selecionadas (3): gh obsidian rider' <<< "$out"
out="$(plan --docker-only --virtualbox-only --tools-only --warp-only --obsidian-only)"
grep -Fxq '[INFO] Ferramentas selecionadas (5): docker virtualbox system-tools warp obsidian' <<< "$out"
out="$(plan --obsidian-only --browsers-only --with-edge --with-chrome --docker-only --with-docker-desktop --edge-only)"
grep -Fxq '[INFO] Ferramentas selecionadas (5): obsidian chrome edge docker docker-desktop' <<< "$out"
if [[ "$(uname -m)" == x86_64 ]]; then
  out="$(plan --obsidian-only --downloader-studio-only)"
  grep -Fxq '[INFO] Ferramentas selecionadas (2): obsidian downloader-studio' <<< "$out"
fi
for bad in '--obsidian-only --unknown-only' '--obsidian-only --install-only unknown' \
  '--obsidian-only --install-only' '--obsidian-only --browsers-only' \
  '--obsidian-only --docker-only --with-chrome' '--obsidian-only --with-docker-desktop' \
  '--obsidian-only --install-only --browsers-only' '--obsidian-only --docker-only --with-all-tools'; do
  read -ra words <<< "$bad"
  if plan "${words[@]}" >/dev/null 2>&1; then exit 1; fi
done
[[ ! -e "$XDG_STATE_HOME" && ! -e "$XDG_CONFIG_HOME" ]]
echo "[OK] $count ferramentas: catalogo, aliases, simulacao, lotes, legado e conflitos"

# Verifica o despacho exato sem executar um gerenciador de pacotes.
calls="$TMP/calls"
: > "$calls"
warn() { :; }
require_cmd() { :; }
has_package() { grep -Fxq "native $1" "$calls"; }
package_install_safe() { shift; printf 'native %s\n' "$@" >> "$calls"; }
flatpak_install_app() { printf 'flatpak %s\n' "$1" >> "$calls"; }
only_run chrome
[[ "$(cat "$calls")" == 'flatpak com.google.Chrome' ]]
: > "$calls"
only_run dbeaver
[[ "$(cat "$calls")" == 'flatpak io.dbeaver.DBeaverCommunity' ]]
: > "$calls"
only_run onlyoffice
[[ "$(cat "$calls")" == 'flatpak org.onlyoffice.desktopeditors' ]]
: > "$calls"
only_run wine
only_run wine
[[ "$(cat "$calls")" == 'native wine' ]]
: > "$calls"
only_run node
[[ "$(cat "$calls")" == $'native nodejs\nnative npm' ]]
: > "$calls"
vscode_installed() { [[ -s "$calls" ]]; }
setup_vscode() { echo vscode >> "$calls"; }
only_run vscode
[[ "$(cat "$calls")" == vscode ]]
: > "$calls"
dev_ai_command_exists() { grep -Fxq "npm $1" "$calls"; }
only_nvm() { echo nvm >> "$calls"; }
setup_npm_ai_tools() { echo "npm $1" >> "$calls"; }
only_run codex
[[ "$(cat "$calls")" == $'nvm\nnpm codex' ]]
: > "$calls"
setup_docker_desktop() { echo desktop >> "$calls"; }
docker_desktop_installed() { grep -Fxq desktop "$calls"; }
setup_docker_engine() { echo engine >> "$calls"; }
only_run docker-desktop
[[ "$(cat "$calls")" == desktop ]]
flatpak_install_app() { return 42; }
rc=0; only_run firefox || rc=$?
[[ "$rc" == 42 ]]
package_install_safe() { :; }
if only_run git; then exit 1; fi
echo '[OK] despacho individual, idempotencia, Docker Desktop sem Engine explicito e falhas'

# Exercicio real do roteamento com copia temporaria e somente instalador mock.
if [[ "$EUID" != 0 ]]; then
  mkdir -p "$TMP/repo"
  cp "$ROOT/install.sh" "$TMP/repo/"
  cp -R "$ROOT/lib" "$TMP/repo/"
  export ONLY_TEST_CALLS="$TMP/dispatch"
  cat >> "$TMP/repo/lib/only-tools.sh" <<'MOCK'
only_run() {
  [[ -z "$PROFILE" && "$PROFILE_AUTOMATIC" == 0 ]] || return 99
  [[ "$YES" == 1 ]] || return 98
  echo "$1" >> "$ONLY_TEST_CALLS"
  if [[ "${ONLY_TEST_FAIL_NAME:-}" == "$1" ]]; then return "${ONLY_TEST_FAIL:-42}"; fi
  # Mutacoes de um instalador nao devem vazar para a proxima ferramenta.
  PROFILE=mock
  cd /
  return 0
}
MOCK
  bash "$TMP/repo/install.sh" --obsidian-only --ai-only --dotnet-only --rider-only --obsidian-only --yes
  [[ "$(cat "$ONLY_TEST_CALLS")" == $'obsidian\nai\ndotnet\nrider' ]]
  : > "$ONLY_TEST_CALLS"
  bash "$TMP/repo/install.sh" --docker-only --with-docker-desktop --browsers-only --with-firefox --install-only firefox --yes
  [[ "$(cat "$ONLY_TEST_CALLS")" == $'docker\ndocker-desktop\nfirefox' ]]
  : > "$ONLY_TEST_CALLS"
  bash "$TMP/repo/install.sh" --obsidian-only --ai-only --dry-run --yes
  [[ ! -s "$ONLY_TEST_CALLS" ]]
  if bash "$TMP/repo/install.sh" --obsidian-only --install-only unknown --yes; then exit 1; fi
  [[ ! -s "$ONLY_TEST_CALLS" ]]
  if bash "$TMP/repo/install.sh" --obsidian-only --rider-only --with-node --yes; then exit 1; fi
  [[ ! -s "$ONLY_TEST_CALLS" ]]
  if bash "$TMP/repo/install.sh" --obsidian-only --rider-only </dev/null; then exit 1; fi
  [[ ! -s "$ONLY_TEST_CALLS" ]]
  rc=0
  ONLY_TEST_FAIL_NAME=ai ONLY_TEST_FAIL=42 bash "$TMP/repo/install.sh" --obsidian-only --ai-only --dotnet-only --rider-only --yes >"$TMP/failed" 2>&1 || rc=$?
  [[ "$rc" == 42 && "$(cat "$ONLY_TEST_CALLS")" == $'obsidian\nai' ]]
  grep -Fq 'Falha em ai (codigo 42). Lote interrompido.' "$TMP/failed"
  if grep -Fq 'Instalacao isolada concluida' "$TMP/failed"; then exit 1; fi
  [[ ! -e "$XDG_STATE_HOME" && ! -e "$XDG_CONFIG_HOME" ]]
fi
echo '[OK] isolamento sem registro do perfil ou ajustes no HOME'
