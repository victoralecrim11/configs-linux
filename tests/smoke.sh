#!/usr/bin/env bash
# Testes somente de leitura: NAO usa sudo/apt, NAO modifica configuracoes.
set -Eeuo pipefail
export XDG_CURRENT_DESKTOP=KDE
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
for script in "$ROOT/install.sh" "$ROOT"/lib/*.sh "$ROOT"/scripts/*.sh; do
  bash -n "$script"
done
echo "[OK] sintaxe Bash"
# Wallpaper resolver: temporary fixtures, no KDE session or writes to real HOME.
(
  source "$ROOT/lib/kde-wallpaper.sh"
  data="$(mktemp -d)"
  trap 'rm -rf -- "$data"' EXIT
  mkdir -p "$data/wallpapers/garuda-wallpapers" "$data/wallpapers/Layan/contents/images" "$data/wallpapers/Nuvole/contents/images" "$data/wallpapers/Nuvole/contents/images_dark"
  for image in garuda-wallpapers/Maldrakor.jpg Layan/contents/images/test.png Nuvole/contents/images/light.png Nuvole/contents/images_dark/dark.png; do
    printf 'fixture' > "$data/wallpapers/$image"
  done
  [[ "$(kde_wallpaper_resolve garuda-dr460nized "$data")" == "$data/wallpapers/garuda-wallpapers/Maldrakor.jpg" ]]
  [[ "$(kde_wallpaper_resolve layan-minimalist-modern "$data")" == "$data/wallpapers/Layan/contents/images/test.png" ]]
  [[ "$(kde_wallpaper_resolve breeze-classico "$data")" == "$data/wallpapers/Nuvole/contents/images/light.png" ]]
  [[ "$(kde_wallpaper_resolve breeze-escuro-dock "$data")" == "$data/wallpapers/Nuvole/contents/images_dark/dark.png" ]]
  for recipe in sweet-kde-videoyt catppuccin-mocha-videoyt windows11-modern; do
    image="$(kde_wallpaper_resolve "$recipe" "$data")"
    [[ -s "$image" ]]
    grep -q '<svg ' "$image"
    [[ "$(kde_wallpaper_resolve "$recipe" "$data")" == "$image" ]]
  done
  ! kde_wallpaper_resolve personalizado "$data"
  rm -- "$data/wallpapers/garuda-wallpapers/Maldrakor.jpg"
  ! kde_wallpaper_resolve garuda-dr460nized "$data"
  busctl() { printf '%s\n' "$*" >> "$data/calls"; }
  kwriteconfig6() { printf '%s\n' "$*" >> "$data/calls"; }
  kde_wallpaper_apply "$data/wallpapers/Nuvole/contents/images/light.png" "$data"
  grep -q 'evaluateScript' "$data/calls"
  grep -q 'kscreenlockerrc.*WallpaperPlugin' "$data/calls"
  grep -q 'kscreenlockerrc.*--key Image file://' "$data/calls"
)
echo "[OK] wallpapers KDE: sete presets, fallback, recursos ausentes e chamadas simuladas"

# Regressao Debian 13: fonte OBS nao pode ser criada como 0600.
# A instalacao usa umask 077; escrever com "sudo tee" deixava APT ilegivel
# para o usuario e fazia o pacote Krema parecer indisponivel.
python3 - "$ROOT/lib/krema.sh" <<'PY'
from pathlib import Path
import sys
source = Path(sys.argv[1]).read_text()
checks = {
  "reparar arquivo existente": 'sudo chmod 0644 "$source_file"',
  "criar fonte APT com permissao adequada": 'sudo install -m 0644 "$tmpdir/krema-obs.list" "$source_file"',
  "bloquear fonte que continua inacessivel": 'die "Fonte OBS inacessivel para o usuario: $source_file"',
  "evitar sobrescrever fontes inesperadas": 'Conteudo inesperado em $source_file',
}
for desc, expected in checks.items():
  if expected not in source:
    raise SystemExit(f"Falha de regressao Krema OBS: {desc}")
if "sudo tee /etc/apt/sources.list.d/krema-obs.list" in source:
  raise SystemExit("Regressao Krema OBS: sudo tee cria arquivo 0600 sob umask 077")
PY
echo "[OK] OBS Krema com permissao APT 0644 e reparo idempotente"
# Shell sem variaveis da sessao grafica (ex.: su - victor) deve receber
# diagnostico, sem instalar pacotes, exigir sudo ou falsificar Wayland.
if out="$(env -u XDG_SESSION_TYPE -u XDG_CURRENT_DESKTOP \
  -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR \
  bash "$ROOT/install.sh" --dry-run --os-release "$ROOT/tests/fixtures/debian-13.os-release" --check-session 2>&1)"; then
  echo "[ERRO] --check-session aceitou shell sem sessao KDE Wayland." >&2
  exit 1
fi
grep -q 'XDG_SESSION_TYPE=<ausente>' <<< "$out"
grep -q 'Socket Wayland: ausente ou inacessivel' <<< "$out"
grep -q 'A instalacao Premium nao deve continuar' <<< "$out"
echo "[OK] diagnostico sem sessao Wayland e sem sudo"
# Caminho positivo: um socket Unix simulado representa um Wayland disponivel
# para o teste. Nenhuma aplicacao grafica e iniciada.
python3 - "$ROOT" <<'PY'
import os, socket, subprocess, sys, tempfile
root = sys.argv[1]
with tempfile.TemporaryDirectory() as d:
    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        sock.bind(os.path.join(d, "wayland-test"))
        env = dict(os.environ)
        env.update(XDG_SESSION_TYPE="wayland", XDG_CURRENT_DESKTOP="KDE",
                   WAYLAND_DISPLAY="wayland-test", XDG_RUNTIME_DIR=d)
        proc = subprocess.run(["bash", os.path.join(root, "install.sh"), "--dry-run", "--os-release", os.path.join(root,"tests/fixtures/debian-13.os-release"), "--check-session"],
                              env=env, text=True, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, timeout=15)
        if proc.returncode != 0 or "Sessao KDE Plasma Wayland acessivel" not in proc.stdout:
            print(proc.stdout, file=sys.stderr)
            raise SystemExit("Teste de sessao Wayland valida falhou.")
    finally:
        sock.close()
PY
echo "[OK] sessao KDE Wayland com socket valido reconhecida"
out="$(bash "$ROOT/install.sh" --dry-run --profile premium --os-release "$ROOT/tests/fixtures/ubuntu-26.04.os-release")"
grep -q 'Backend: ubuntu' <<< "$out"
grep -q 'PPA isac322/krema' <<< "$out"
echo "[OK] Ubuntu 26.04 + Premium"
out="$(bash "$ROOT/install.sh" --dry-run --profile full --with-dotnet --with-vscode --os-release "$ROOT/tests/fixtures/debian-13.os-release")"
grep -q 'Backend: debian' <<< "$out"
grep -q 'OBS Debian_13' <<< "$out"
grep -q 'packages-microsoft-prod.deb' <<< "$out"
echo "[OK] Debian 13 + Full"
out="$(bash "$ROOT/install.sh" --dry-run --profile visual --os-release "$ROOT/tests/fixtures/ubuntu-26.04.os-release")"
grep -q 'Perfil: premium' <<< "$out"
echo "[OK] alias visual"
out="$(bash "$ROOT/install.sh" --dry-run --profile dev-fullstack --with-node --with-docker --os-release "$ROOT/tests/fixtures/debian-13.os-release")"
grep -q 'Modulos solicitados: node,docker' <<< "$out"
grep -q 'Perfil: dev-fullstack' <<< "$out"
alias_out="$(bash "$ROOT/install.sh" --dry-run --profile dev --os-release "$ROOT/tests/fixtures/debian-13.os-release")"
grep -q 'Perfil: dev-fullstack' <<< "$alias_out"
echo "[OK] dev-fullstack com alias dev e extras"
out="$(bash "$ROOT/install.sh" --dry-run --profile premium --os-release "$ROOT/tests/fixtures/fedora-45.os-release")"
grep -q 'Backend: fedora' <<< "$out"
out="$(bash "$ROOT/install.sh" --dry-run --profile dev-fullstack --os-release "$ROOT/tests/fixtures/debian-12.os-release")"
grep -q 'Backend: debian' <<< "$out"
echo "[OK] Fedora e Debian de outra versao aceitos"
if bash "$ROOT/install.sh" --profile dev-fullstack --yes --os-release "$ROOT/tests/fixtures/debian-13.os-release" > /dev/null 2>&1; then
  echo "[ERRO] override de OS permitido em instalacao real." >&2; exit 1
fi
echo "[OK] override de distro permitido somente em simulacao"
# LMDE e Mint usam Cinnamon sem Krema/Discover.
for fixture in lmde-7 mint-22.3; do
  for profile in dev-fullstack premium full; do
    out="$(XDG_CURRENT_DESKTOP=X-Cinnamon bash "$ROOT/install.sh" --dry-run --profile "$profile" --os-release "$ROOT/tests/fixtures/$fixture.os-release")"
    grep -q 'Mint Software Manager' <<< "$out"
    if grep -qE 'Krema|Discover' <<< "$out"; then echo "[ERRO] backend Cinnamon usou KDE" >&2; exit 1; fi
    if [[ "$profile" != dev-fullstack ]]; then grep -q 'Premium Cinnamon: Plank' <<< "$out"; fi
  done
done
for name in cinnamon-macos cinnamon-sweet cinnamon-catppuccin cinnamon-minimalist cinnamon-windows11 cinnamon-classic; do
  bash "$ROOT/scripts/perfis-cinnamon.sh" listar | grep -Fxq "$name"
  bash "$ROOT/scripts/perfis-cinnamon.sh" aplicar "$name" --dry-run
  out="$(bash "$ROOT/scripts/perfis-cinnamon.sh" aplicar bash scripts/perfis-cinnamon.sh aplicar "$name" --dry-run 2>&1)"
  grep -Fq "Comando duplicado detectado" <<< "$out"
  grep -Fq "SIMULACAO Cinnamon: aplicar $name;" <<< "$out"
done
if bash "$ROOT/scripts/perfis-cinnamon.sh" aplicar invalido --dry-run; then exit 1; fi
if bash "$ROOT/scripts/perfis-cinnamon.sh" aplicar cinnamon-macos extra --dry-run; then exit 1; fi
if bash "$ROOT/scripts/perfis-cinnamon.sh" aplicar --dry-run; then exit 1; fi
if bash "$ROOT/scripts/perfis-cinnamon.sh" aplicar bash scripts/perfis-cinnamon.sh aplicar invalido --dry-run; then exit 1; fi
bash "$ROOT/scripts/perfis-cinnamon.sh" --dry-run aplicar cinnamon-minimalist
bash "$ROOT/scripts/perfis-cinnamon.sh" --help | grep -q "cinnamon-classic"
for fixture in ubuntu-26.04 debian-13 lmde-7 mint-22.3 cachyos; do
  for profile in premium dev-fullstack full; do
    out="$(bash "$ROOT/install.sh" --dry-run --profile "$profile" --os-release "$ROOT/tests/fixtures/$fixture.os-release")"
    ! grep -Fq '.NET SDK 10, .NET Runtime 10 e ASP.NET Core Runtime 10' <<< "$out"
    if [[ "$profile" == premium ]]; then
      if grep -q "Distrobox: release oficial" <<< "$out"; then exit 1; fi
    else
      grep -q "Distrobox: release oficial" <<< "$out"
      if grep -Eq "Catalogo Developer:.*(distrobox|podman)" <<< "$out"; then exit 1; fi
    fi
  done
done
bash "$ROOT/install.sh" --dry-run --profile premium --with-dotnet --os-release "$ROOT/tests/fixtures/debian-13.os-release" >/dev/null
bash "$ROOT/scripts/catalogo-visual-kde.sh" instalar windows11-modern --dry-run | grep -q 'dock=off'
echo "[OK] .NET opcional e Windows 11 KDE"
echo "[OK] Cinnamon: perfis, dry-run, argumentos duplicados e isolamento KDE"
bash "$ROOT/tests/cinnamon-themes-smoke.sh"
bash "$ROOT/tests/cinnamon-layout-smoke.sh"
bash "$ROOT/tests/plank-login-smoke.sh"
bash "$ROOT/tests/cinnamon-shortcuts-smoke.sh"
bash "$ROOT/tests/botoes-cinnamon-smoke.sh"
bash "$ROOT/tests/kde-dark-smoke.sh"
bash "$ROOT/tests/copyq-cinnamon-smoke.sh"
bash "$ROOT/tests/cinnamon-gestures-smoke.sh"
bash "$ROOT/tests/cachyos-smoke.sh"
bash "$ROOT/tests/install-status-smoke.sh"
bash "$ROOT/tests/flatpak-discover-smoke.sh"
bash "$ROOT/tests/dev-ai-tools-smoke.sh"
bash "$ROOT/tests/google-dev-smoke.sh"
bash "$ROOT/tests/vscode-source-smoke.sh"
bash "$ROOT/tests/rider-smoke.sh"
bash "$ROOT/tests/theia-smoke.sh"
bash "$ROOT/tests/lm-studio-smoke.sh"
bash "$ROOT/tests/php-dev-smoke.sh"
bash "$ROOT/tests/adaptive-smoke.sh"
bash "$ROOT/tests/profile-auto-smoke.sh"
bash "$ROOT/tests/docker-smoke.sh"
bash "$ROOT/tests/distrobox-smoke.sh"
bash "$ROOT/tests/warp-smoke.sh"
bash "$ROOT/tests/virtualbox-smoke.sh"
bash "$ROOT/tests/system-tools-smoke.sh"
bash "$ROOT/tests/windows-compat-smoke.sh"
bash "$ROOT/tests/lean-startup-smoke.sh"
bash "$ROOT/tests/xfce-magic-lamp-smoke.sh"
bash "$ROOT/tests/xfce-taskbar-smoke.sh"
bash "$ROOT/tests/desktop-restore-smoke.sh"
bash "$ROOT/tests/clean-profile-smoke.sh"
echo "Todos os testes de smoke passaram. Nenhuma instalacao foi executada."

