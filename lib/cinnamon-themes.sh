#!/usr/bin/env bash
# Temas Cinnamon: somente arquivos de tema, sem sudo nem instaladores upstream.
CINNAMON_CATPPUCCIN_DEFAULT='catppuccin-mocha-mauve-standard+default'
cinnamon_theme_path() {
  local name="$1" dir
  [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._+-]*$ ]] || return 1
  for dir in "$HOME/.themes/$name" "${XDG_DATA_HOME:-$HOME/.local/share}/themes/$name" "/usr/share/themes/$name"; do
    if [[ -s "$dir/cinnamon/cinnamon.css" ]]; then printf '%s\n' "$dir"; return 0; fi
  done
  return 1
}
cinnamon_theme_name() {
  case "$1" in
    cinnamon-sweet) printf '%s\n' "${CINNAMON_SWEET_THEME:-Sweet}" ;;
    cinnamon-catppuccin)
      if [[ -n "${CINNAMON_CATPPUCCIN_THEME:-}" ]]; then
        printf '%s\n' "$CINNAMON_CATPPUCCIN_THEME"
      elif cinnamon_theme_path Catppuccin-Mocha >/dev/null; then
        printf '%s\n' Catppuccin-Mocha
      else
        printf '%s\n' "$CINNAMON_CATPPUCCIN_DEFAULT"
      fi ;;
    *) return 1 ;;
  esac
}
cinnamon_theme_fetch() (
  set -Eeuo pipefail
  local profile="$1" name="$2" root="${XDG_DATA_HOME:-$HOME/.local/share}/themes" stage src
  if cinnamon_theme_path "$name" >/dev/null; then info "Tema existente preservado: $name"; exit 0; fi
  case "$profile:$name" in
    cinnamon-sweet:Sweet|cinnamon-catppuccin:catppuccin-mocha-mauve-standard+default) ;;
    *) die "Tema personalizado '$name' ausente. Instale-o ou remova a variavel de personalizacao." ;;
  esac
  [[ ! -e "$HOME/.themes/$name" && ! -L "$HOME/.themes/$name" && ! -e "$root/$name" && ! -L "$root/$name" ]] ||
    die "Tema '$name' existe mas esta incompleto. Renomeie a pasta existente antes de instalar."
  mkdir -p -- "$root"
  stage="$(mktemp -d "$root/.linux-hybrid-theme.XXXXXXXX")"
  trap 'rm -rf -- "$stage"' EXIT
  if [[ "$profile" == cinnamon-sweet ]]; then
    require_cmd git
    info "Baixando Sweet (EliverLara, revisao c405a6a)..."
    src="$stage/$name"
    git init -q "$src"
    git -C "$src" fetch --depth 1 https://github.com/EliverLara/Sweet.git c405a6a73878ce3beb4323d26bc6fa674a485f36
    git -C "$src" checkout --quiet --detach FETCH_HEAD
    [[ "$(git -C "$src" rev-parse HEAD)" == c405a6a73878ce3beb4323d26bc6fa674a485f36 ]] || die "Revisao Sweet inesperada."
    rm -rf -- "$src/.git"
  else
    require_cmd curl; require_cmd python3
    info "Baixando Catppuccin GTK v1.0.3 (Mocha Mauve)..."
    curl --fail --show-error --location --retry 2 --connect-timeout 15 --max-time 180 \
      "https://github.com/catppuccin/gtk/releases/download/v1.0.3/$name.zip" -o "$stage/theme.zip"
    python3 - "$stage/theme.zip" "$stage" "$name" <<'PY'
import sys, zipfile
from pathlib import PurePosixPath
archive, dest, name = sys.argv[1:]
with zipfile.ZipFile(archive) as z:
    members = z.infolist()
    if not members or sum(m.file_size for m in members) > 256 * 1024 * 1024:
        raise SystemExit("Arquivo de tema vazio ou grande demais.")
    for m in members:
        p = PurePosixPath(m.filename)
        if not p.parts or p.is_absolute() or p.parts[0] != name or ".." in p.parts or "\\" in m.filename:
            raise SystemExit("Caminho inesperado no ZIP.")
    z.extractall(dest)
PY
    src="$stage/$name"
  fi
  [[ -s "$src/cinnamon/cinnamon.css" && -s "$src/gtk-3.0/gtk.css" ]] ||
    die "Pacote de tema sem CSS Cinnamon/GTK3; visual atual preservado."
  # -n evita substituir um tema instalado por outro processo durante o download.
  mv -T -n -- "$src" "$root/$name"
  [[ ! -e "$src" ]] || die "Tema apareceu durante o download; nenhum arquivo foi sobrescrito."
  cinnamon_theme_path "$name" >/dev/null || die "Tema instalado nao foi localizado."
  info "Tema instalado para o usuario: $name"
)
cinnamon_theme_apply() {
  local name="$1" dir
  dir="$(cinnamon_theme_path "$name")" || die "Tema nao encontrado: $name"
  gsettings set org.cinnamon.theme name "$name"
  if [[ -s "$dir/gtk-3.0/gtk.css" ]]; then
    gsettings set org.cinnamon.desktop.interface gtk-theme "$name"
  else
    warn "Tema sem GTK3; tema de aplicativos preservado."
  fi
  if [[ -s "$dir/metacity-1/metacity-theme-3.xml" || -s "$dir/metacity-1/metacity-theme-1.xml" ]]; then
    if gsettings list-keys org.cinnamon.desktop.wm.preferences | grep -Fxq theme; then
      gsettings set org.cinnamon.desktop.wm.preferences theme "$name"
    fi
  fi
}
