#!/usr/bin/env bash
# Teste isolado de estado e inventario: sem sudo, APT ou mudancas no KDE real.
set -Eeuo pipefail
export XDG_CURRENT_DESKTOP=KDE
DESKTOP_KIND=kde
PROJECT_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home"
export XDG_STATE_HOME="$TMP/state"
export PATH="$TMP/mock:$PATH"
mkdir -p "$HOME" "$TMP/mock"
cat > "$TMP/mock/dpkg-query" <<'SH'
#!/usr/bin/env bash
pkg="${@: -1}"
[[ "$pkg" != "${TEST_MISSING_PACKAGE:-}" ]] || exit 1
if [[ "$pkg" == lm-studio && "${TEST_MISSING_TOOL:-}" == lm-studio ]]; then exit 1; fi
if [[ "$pkg" == code && "${TEST_MISSING_TOOL:-}" == code-half-configured ]]; then printf "install ok half-configured"; exit 0; fi
printf 'install ok installed'
SH
cat > "$TMP/mock/flatpak" <<'SH'
#!/usr/bin/env bash
[[ "$1" == info ]] || exit 1
case "${@: -1}" in
  com.google.Chrome|com.microsoft.Edge|org.mozilla.firefox|com.visualstudio.code|io.dbeaver.DBeaverCommunity|org.onlyoffice.desktopeditors|io.github.thetumultuousunicornofdarkness.cpu-x|com.usebottles.bottles|net.lutris.Lutris|com.heroicgameslauncher.hgl) [[ "${TEST_MISSING_TOOL:-}" != "${@: -1}" ]] ;;
  com.ktechpit.whatsie) [[ "${TEST_MISSING_TOOL:-}" != whatsie ]] ;;
  md.obsidian.Obsidian) [[ "${TEST_MISSING_TOOL:-}" != obsidian ]] ;;
  *) exit 0 ;;
esac
SH
cat > "$TMP/mock/krema" <<'SH'
#!/usr/bin/env bash
exit 0
SH
chmod +x "$TMP/mock/"*
# NVM/Node/npm tambem fazem parte do inventario. Simule-os no HOME isolado,
# sem depender de instalacoes do runner nem baixar ferramentas.
export NVM_DIR="$HOME/.nvm"
mkdir -p "$NVM_DIR/versions/node/v22.0.0/bin"
cat > "$NVM_DIR/nvm.sh" <<'SH'
nvm() {
  [[ "$1" == use && "$2" == default ]] || return 1
  export PATH="$NVM_DIR/versions/node/v22.0.0/bin:$PATH"
}
SH
for executable in node npm claude codex openclaude opencode gemini agy chatgpt code antigravity-ide desktop-commander; do
  printf '#!/usr/bin/env bash\nprintf "mock-version\\n"\n' > "$NVM_DIR/versions/node/v22.0.0/bin/$executable"
  chmod +x "$NVM_DIR/versions/node/v22.0.0/bin/$executable"
done
cat > "$NVM_DIR/versions/node/v22.0.0/bin/npm" <<'SH'
#!/usr/bin/env bash
if [[ "$1" == prefix ]]; then echo "$NVM_DIR/versions/node/v22.0.0"; else echo mock-version; fi
SH
for sdk in antigravity-sdk adk; do
  mkdir -p "$HOME/.local/opt/configs-linux-google/$sdk/bin"
  cp "$TMP/mock/krema" "$HOME/.local/opt/configs-linux-google/$sdk/bin/python"
done
mkdir -p "$HOME/.local/bin"
cp "$TMP/mock/krema" "$HOME/.local/bin/mise"
cp "$TMP/mock/krema" "$HOME/.local/bin/rider"
for mode in local remote; do cp "$PROJECT_ROOT/scripts/desktop-commander-launcher.sh" "$HOME/.local/bin/desktop-commander-$mode"; chmod +x "$HOME/.local/bin/desktop-commander-$mode"; done
cp "$TMP/mock/krema" "$TMP/mock/claude-desktop"
cat > "$TMP/mock/php" <<'SH'
#!/usr/bin/env bash
printf '%s\n' ctype curl dom fileinfo filter hash mbstring openssl pcre PDO session tokenizer xml bcmath intl gd zip pdo_mysql pdo_pgsql pdo_sqlite mysqli
SH
cp "$TMP/mock/krema" "$TMP/mock/composer"
cat > "$TMP/mock/dotnet" <<'SH'
#!/usr/bin/env bash
case "$1" in
  --list-sdks) printf '10.0.100 [mock]\n' ;;
  --list-runtimes) printf 'Microsoft.NETCore.App 10.0.0 [mock]\nMicrosoft.AspNetCore.App 10.0.0 [mock]\n' ;;
  *) exit 1 ;;
esac
SH
chmod +x "$TMP/mock/dotnet"
chmod +x "$TMP/mock/php" "$TMP/mock/composer"
cat > "$TMP/mock/docker" <<'SH'
#!/usr/bin/env bash
case "$1" in
  --version) echo 'Docker version 29.0.0' ;;
  compose|buildx) [[ "${TEST_MISSING_TOOL:-}" != "docker-$1" ]] ;;
  *) exit 1 ;;
esac
SH
cp "$TMP/mock/docker" "$TMP/mock/dockerd"
chmod +x "$TMP/mock/docker" "$TMP/mock/dockerd"
source "$PROJECT_ROOT/lib/core.sh"
source "$PROJECT_ROOT/lib/profile-policy.sh"
source "$PROJECT_ROOT/lib/isolated-dev.sh"
source "$PROJECT_ROOT/lib/zsh.sh"
source "$PROJECT_ROOT/lib/pacman.sh"
source "$PROJECT_ROOT/lib/php-dev.sh"
cat > "$TMP/mock/VBoxManage" <<'SH'
#!/usr/bin/env bash
[[ "${TEST_MISSING_TOOL:-}" != virtualbox ]] && echo 7.2.24
SH
cat > "$TMP/mock/modinfo" <<'SH'
#!/usr/bin/env bash
[[ "${TEST_MISSING_TOOL:-}" != virtualbox-driver ]]
SH
chmod +x "$TMP/mock/VBoxManage" "$TMP/mock/modinfo"
source "$PROJECT_ROOT/lib/docker.sh"
source "$PROJECT_ROOT/lib/virtualbox.sh"
source "$PROJECT_ROOT/lib/dev.sh"
source "$PROJECT_ROOT/lib/flatpak-discover.sh"
source "$PROJECT_ROOT/lib/dev-ai-tools.sh"
source "$PROJECT_ROOT/lib/lm-studio.sh"
source "$PROJECT_ROOT/lib/google-dev.sh"
source "$PROJECT_ROOT/lib/system-tools.sh"
source "$PROJECT_ROOT/lib/windows-compat.sh"
source "$PROJECT_ROOT/lib/install-status.sh"
DISTRO_BACKEND=debian
DISTRO_ID=debian
DISTRO_VERSION=13

# Consulta nao grava nenhum registro sem conclusao.
output="$(bash "$PROJECT_ROOT/install.sh" --status)"
! grep -q '^premium ' <<< "$output"
grep -q 'dev-fullstack.*sem registro' <<< "$output"
! grep -q '^full ' <<< "$output"
[[ ! -e "$XDG_STATE_HOME/linux-hybrid-v2/perfis-instalacao" ]]
bash "$PROJECT_ROOT/install.sh" --profile dev-fullstack --dry-run >/dev/null
[[ ! -e "$XDG_STATE_HOME/linux-hybrid-v2/perfis-instalacao" ]]
echo '[OK] status/dry-run nao geram conclusao falsa'

# Inventario real do mock: todos presentes, inclusive extras.
install_status_check dev "all-tools,node,docker,dotnet,vscode"
[[ "$INSTALL_STATUS_MISSING" == "" ]]
[[ "$INSTALL_STATUS_PRESENT" == "$INSTALL_STATUS_TOTAL" ]]
install_status_write dev concluido "all-tools,node" instalador ""
root="$(install_status_root)"
printf 'version=2\nprofile=premium\nstatus=concluido\n' > "$root/premium.state"
printf 'version=2\nprofile=full\nstatus=concluido\n' > "$root/full.state"
legacy_hash="$(sha256sum "$root/premium.state" "$root/full.state")"
! install_status_write premium concluido none
! install_status_write full concluido none
[[ "$(stat -c '%a' "$(install_status_root)/dev.state")" == 600 ]]
[[ "$(install_status_read "$(install_status_root)/dev.state" status)" == concluido ]]
output="$(bash "$PROJECT_ROOT/install.sh" --list-profiles)"
grep -qE '^dev-fullstack +concluido ' <<< "$output"
! grep -qE '^(premium|full) ' <<< "$output"
[[ "$(sha256sum "$root/premium.state" "$root/full.state")" == "$legacy_hash" ]]
echo '[OK] apenas Dev Fullstack listado; registros anteriores intactos'

# Comando canonico usa o registro historico dev.state sem migrar/sobrescrever.
output="$(bash "$PROJECT_ROOT/install.sh" --verify-profile dev-fullstack)"
grep -q '^\[OK\] dev-fullstack:' <<< "$output"
output="$(bash "$PROJECT_ROOT/install.sh" --verify-profile dev)"
grep -q '^\[OK\] dev-fullstack:' <<< "$output"
[[ -f "$(install_status_root)/dev.state" ]]
[[ ! -e "$(install_status_root)/dev-fullstack.state" ]]
echo '[OK] perfil dev-fullstack e alias dev consultam o mesmo registro legado'

# Falha simulada detectada na consulta, mesmo que o registro diga concluido.
export TEST_MISSING_PACKAGE=openjdk-21-jdk
output="$(bash "$PROJECT_ROOT/install.sh" --status)"
grep -qE '^dev-fullstack +desatualizado ' <<< "$output"
if bash "$PROJECT_ROOT/install.sh" --verify-profile dev-fullstack >/dev/null 2>&1; then
  echo '[ERRO] Dev Fullstack ausente passou na verificacao.' >&2; exit 1
fi
echo '[OK] dependencia ausente invalida resultado anterior'

# Distrobox e Podman ausentes nao invalidam nenhum perfil, inclusive all-tools.
for missing in distrobox podman; do
  export TEST_MISSING_PACKAGE="$missing" TEST_MISSING_TOOL="$missing"
  for profile in dev; do
    install_status_check "$profile" all-tools
    [[ ",$INSTALL_STATUS_MISSING," != *",$missing,"* ]]
  done
done
export TEST_MISSING_TOOL='' TEST_MISSING_PACKAGE=''
echo '[OK] Distrobox e Podman fora do inventario'

# .NET exigido quando conjunto amplo selecionado; flag explicita nao duplica pacote.
export TEST_MISSING_PACKAGE=dotnet-sdk-10.0
for profile in dev; do
  if install_status_check "$profile" all-tools; then exit 1; fi
  [[ "$INSTALL_STATUS_MISSING" == *dotnet-sdk-10.0* ]]
done
export TEST_MISSING_PACKAGE=''
echo '[OK] .NET no conjunto amplo Dev Fullstack'

# Arquivo de registro nunca eh executado; manipula-se como dados.
export TEST_MISSING_PACKAGE=''
install_status_write dev falhou none instalador 'simulacao'
output="$(bash "$PROJECT_ROOT/install.sh" --status)"
grep -qE '^dev-fullstack +falhou ' <<< "$output"
echo '[OK] falha de etapa e status preservados'

# NVM ausente deve invalidar o inventario mesmo com todos os pacotes presentes.
mv "$NVM_DIR/nvm.sh" "$NVM_DIR/nvm.sh.disabled"
if install_status_check dev all-tools; then
  echo '[ERRO] Dev sem NVM passou na verificacao.' >&2; exit 1
fi
[[ "$INSTALL_STATUS_MISSING" == *nvm-node-npm* ]]
mv "$NVM_DIR/nvm.sh.disabled" "$NVM_DIR/nvm.sh"
echo '[OK] NVM ausente invalida inventario Dev'

# Ferramentas adicionais invalidam Dev Fullstack.
export TEST_MISSING_TOOL=obsidian
if install_status_check dev all-tools; then exit 1; fi
[[ "$INSTALL_STATUS_MISSING" == *obsidian-flatpak* ]]
export TEST_MISSING_TOOL=lm-studio
if install_status_check dev all-tools; then exit 1; fi
[[ "$INSTALL_STATUS_MISSING" == *lm-studio* ]]
export TEST_MISSING_TOOL=code-half-configured
if install_status_check dev all-tools; then exit 1; fi
[[ "$INSTALL_STATUS_MISSING" == *code* ]]
unset TEST_MISSING_TOOL
(
  # Simula ausencia mesmo se o runner tiver Codex instalado globalmente.
  dev_ai_command_exists() { [[ "$1" != codex ]]; }
  if install_status_check dev all-tools; then exit 1; fi
  [[ "$INSTALL_STATUS_MISSING" == *codex* ]]
)
echo '[OK] ferramentas IA e Obsidian verificadas em Dev Fullstack'

# Apenas nomes conhecidos podem ser gravados.
if install_status_write '../unsafe' concluido all-tools instalador '' >/dev/null; then
  echo '[ERRO] Perfil nao autorizado aceito.' >&2; exit 1
fi
echo 'Testes de status de instalacao passaram.'

# New desktop tools are required for dev/full, not for the visual-only Premium.
(
  # Nao depender da ausencia do app real no host de desenvolvimento.
  claude_desktop_installed() { return 1; }
  if install_status_check dev all-tools; then exit 1; fi
  [[ "$INSTALL_STATUS_MISSING" == *claude-desktop* ]]
)
mv "$HOME/.local/bin/desktop-commander-remote" "$HOME/.local/bin/desktop-commander-remote.disabled"
if install_status_check dev all-tools; then exit 1; fi
[[ "$INSTALL_STATUS_MISSING" == *desktop-commander* ]]
mv "$HOME/.local/bin/desktop-commander-remote.disabled" "$HOME/.local/bin/desktop-commander-remote"
echo '[OK] Claude Desktop e Desktop Commander verificados no Dev Fullstack'

# Docker Engine, Compose e Buildx no conjunto amplo Dev Fullstack; Desktop somente solicitado.
export TEST_MISSING_TOOL=docker-compose
if install_status_check dev all-tools; then exit 1; fi
[[ "$INSTALL_STATUS_MISSING" == *docker-compose* ]]
unset TEST_MISSING_TOOL
docker_desktop_installed() { return 1; }
if install_status_check dev all-tools,docker-desktop; then exit 1; fi
[[ "$INSTALL_STATUS_MISSING" == *docker-desktop* ]]
install_status_check dev all-tools
echo '[OK] Docker Engine/Compose/Buildx e Desktop opcional no status'

for missing in virtualbox virtualbox-driver; do
  export TEST_MISSING_TOOL="$missing"
  if install_status_check dev all-tools; then exit 1; fi
  [[ "$INSTALL_STATUS_MISSING" == *virtualbox* ]]
done
unset TEST_MISSING_TOOL

# Whatsie e app de uso geral: inventario de todos os perfis desktop.
export TEST_MISSING_TOOL=whatsie
for profile in dev; do
  if install_status_check "$profile" all-tools; then exit 1; fi
  [[ "$INSTALL_STATUS_MISSING" == *whatsie-flatpak* ]]
done
unset TEST_MISSING_TOOL
for profile in dev; do
  install_status_check "$profile" all-tools
done
echo '[OK] Whatsie no inventario dos perfil desktop'

# Clean inventory must not require missing optional modules, but detect Mise,
# explicit Nix, and preserve legacy v1 semantics without pretending Mise existed.
export TEST_MISSING_TOOL=docker-compose
install_status_check dev none
export TEST_MISSING_PACKAGE=dotnet-sdk-10.0
install_status_check dev none
if install_status_check dev dotnet; then exit 1; fi
unset TEST_MISSING_PACKAGE TEST_MISSING_TOOL
nix_installed() { return 1; }
if install_status_check dev nix; then exit 1; fi
[[ ",$INSTALL_STATUS_MISSING," == *,nix,* ]]
mise_installed() { return 1; }
if install_status_check dev none; then exit 1; fi
[[ ",$INSTALL_STATUS_MISSING," == *,mise,* ]]
install_status_check dev legacy-v1
old="$(install_status_root)/old.state"
printf 'version=1\nextras=node\n' > "$old"
[[ "$(profile_record_extras "$old")" == legacy-v1,node ]]
echo '[OK] inventario clean, extras selecionados, e migracao de registro v1 somente leitura'

# Default Dev requires the SDK (not native packages); verify SDK missing.
dotnet_user_installed() { return 1; }
mise_installed() { return 0; }
if install_status_check dev none; then exit 1; fi
[[ ",$INSTALL_STATUS_MISSING," == *,dotnet-sdk-user-10,* ]]
install_status_check dev dotnet
echo '[OK] SDK .NET isolado em Dev Fullstack e alternativa nativa'

dotnet_user_installed() { [[ "${1:-10}" != 11 ]]; }
if install_status_check dev dotnet11; then exit 1; fi
[[ ",$INSTALL_STATUS_MISSING," == *,dotnet-sdk-user-11,* ]]
install_status_check dev none
echo '[OK] SDK .NET 11 somente quando solicitado'

# Rider e extra Dev Fullstack; nao retroage a perfis legados.
mv "$HOME/.local/bin/rider" "$HOME/.local/bin/rider.disabled"
for profile in dev; do
  if install_status_check "$profile" rider; then exit 1; fi
  [[ ",$INSTALL_STATUS_MISSING," == *",rider,"* ]]
done
install_status_check dev none
install_status_check dev legacy-v1
mv "$HOME/.local/bin/rider.disabled" "$HOME/.local/bin/rider"
install_status_check dev rider
echo "[OK] Rider no inventario opcional"

# Theia novo: somente extras explicitamente gravados; registros antigos preservados.
theia_installed() { [[ "${TEST_MISSING_TOOL:-}" != theia ]]; }
export TEST_MISSING_TOOL=theia
for profile in dev; do
  if install_status_check "$profile" theia; then exit 1; fi
  [[ ",$INSTALL_STATUS_MISSING," == *",theia,"* ]]
done
install_status_check dev none
install_status_check dev legacy-v1
install_status_check dev all-tools
unset TEST_MISSING_TOOL
install_status_check dev theia
export TEST_MISSING_PACKAGE=openjdk-21-jdk
if install_status_check dev theia; then exit 1; fi
[[ ",$INSTALL_STATUS_MISSING," == *",openjdk-21-jdk,"* ]]
unset TEST_MISSING_PACKAGE
echo '[OK] Theia e JDK no inventario opcional'


# Extras Windows independentes; registros antigos continuam sem requisitos novos.
export TEST_MISSING_TOOL=com.usebottles.bottles
for profile in dev; do
  if install_status_check "$profile" windows-apps; then exit 1; fi
  [[ ",$INSTALL_STATUS_MISSING," == *",com.usebottles.bottles,"* ]]
  install_status_check "$profile" all-tools
done
unset TEST_MISSING_TOOL
export TEST_MISSING_PACKAGE=winetricks
if install_status_check dev windows-apps; then exit 1; fi
[[ ",$INSTALL_STATUS_MISSING," == *",winetricks,"* ]]
unset TEST_MISSING_PACKAGE
export TEST_MISSING_TOOL=net.lutris.Lutris
if install_status_check dev windows-games; then exit 1; fi
[[ ",$INSTALL_STATUS_MISSING," == *",net.lutris.Lutris,"* ]]
unset TEST_MISSING_TOOL
install_status_check dev windows-apps,windows-games
echo '[OK] inventario Windows, componentes ausentes e all-tools legado'

source "$PROJECT_ROOT/lib/downloader-studio.sh"
studio_installed() { return 1; }
install_status_check dev all-tools
if install_status_check dev downloader-studio; then exit 1; fi
[[ ",$INSTALL_STATUS_MISSING," == *,video-downloader-studio,* ]]
studio_installed() { return 0; }
install_status_check dev downloader-studio
echo '[OK] Studio: inventario apenas quando registrado'

# Novos registros verificam IDs Flatpak; os antigos mantem os pacotes nativos.
install_status_check dev chrome-flatpak,edge-flatpak,firefox-flatpak,vscode-flatpak,dbeaver,onlyoffice
for id in com.google.Chrome com.microsoft.Edge org.mozilla.firefox com.visualstudio.code io.dbeaver.DBeaverCommunity org.onlyoffice.desktopeditors; do
  if TEST_MISSING_TOOL="$id" install_status_check dev chrome-flatpak,edge-flatpak,firefox-flatpak,vscode-flatpak,dbeaver,onlyoffice; then exit 1; fi
  grep -Fq "$id" <<< "$INSTALL_STATUS_MISSING"
done
install_status_check dev system-tools,system-tools-flatpak
if TEST_MISSING_TOOL=io.github.thetumultuousunicornofdarkness.cpu-x install_status_check dev system-tools,system-tools-flatpak; then exit 1; fi
grep -Fq io.github.thetumultuousunicornofdarkness.cpu-x <<< "$INSTALL_STATUS_MISSING"
TEST_MISSING_TOOL=io.github.thetumultuousunicornofdarkness.cpu-x install_status_check dev system-tools
TEST_MISSING_TOOL=com.google.Chrome install_status_check dev chrome,edge
TEST_MISSING_TOOL=io.dbeaver.DBeaverCommunity install_status_check dev all-tools
TEST_MISSING_TOOL=io.dbeaver.DBeaverCommunity install_status_check dev legacy-v1
TEST_MISSING_TOOL=org.onlyoffice.desktopeditors install_status_check dev none
TEST_MISSING_TOOL=org.onlyoffice.desktopeditors install_status_check dev all-tools
TEST_MISSING_TOOL=org.onlyoffice.desktopeditors install_status_check dev legacy-v1
echo '[OK] inventario Flatpak novo e compatibilidade nativa legada'

# Novos registros base incluem Zsh; antigos nao exigem o pacote ou bloco.
TEST_MISSING_PACKAGE=zsh install_status_check dev none
zsh_configured() { return 1; }
if install_status_check dev zsh; then exit 1; fi
[[ ",$INSTALL_STATUS_MISSING," == *,zsh-path,* ]]
zsh_configured() { return 0; }
install_status_check dev zsh
if TEST_MISSING_PACKAGE=zsh install_status_check dev zsh; then exit 1; fi
[[ ",$INSTALL_STATUS_MISSING," == *,zsh,* ]]
echo '[OK] inventario Zsh novo, legado preservado'
