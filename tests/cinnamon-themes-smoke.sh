#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home" XDG_DATA_HOME="$TMP/data"
unset CINNAMON_SWEET_THEME CINNAMON_CATPPUCCIN_THEME
mkdir -p "$HOME"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/cinnamon-themes.sh"
git() {
  case "$1" in
    init) mkdir -p "$3/.git" "$3/cinnamon" "$3/gtk-3.0"
      printf 'fixture' > "$3/cinnamon/cinnamon.css"
      printf 'fixture' > "$3/gtk-3.0/gtk.css" ;;
    -C) case "$3" in
      fetch|checkout) : ;;
      rev-parse) echo c405a6a73878ce3beb4323d26bc6fa674a485f36 ;;
      *) return 1 ;;
    esac ;;
    *) return 1 ;;
  esac
}
curl() {
  local dest="${@: -1}"
  cp "$TMP/fixture.zip" "$dest"
}
gsettings() { printf '%s\n' "$*" >> "$TMP/settings"; }
[[ "$(cinnamon_theme_name cinnamon-sweet)" == Sweet ]]
[[ "$(cinnamon_theme_name cinnamon-catppuccin)" == "$CINNAMON_CATPPUCCIN_DEFAULT" ]]
cinnamon_theme_fetch cinnamon-sweet Sweet
[[ -s "$XDG_DATA_HOME/themes/Sweet/cinnamon/cinnamon.css" ]]
[[ ! -e "$XDG_DATA_HOME/themes/Sweet/.git" ]]
printf 'user-custom' > "$XDG_DATA_HOME/themes/Sweet/cinnamon/cinnamon.css"
cinnamon_theme_fetch cinnamon-sweet Sweet
[[ "$(cat "$XDG_DATA_HOME/themes/Sweet/cinnamon/cinnamon.css")" == user-custom ]]
python3 - "$TMP/fixture.zip" "$CINNAMON_CATPPUCCIN_DEFAULT" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as z:
    for f in ("cinnamon/cinnamon.css", "gtk-3.0/gtk.css"):
        z.writestr(sys.argv[2] + "/" + f, "fixture")
PY
cinnamon_theme_fetch cinnamon-catppuccin "$CINNAMON_CATPPUCCIN_DEFAULT"
cinnamon_theme_apply "$CINNAMON_CATPPUCCIN_DEFAULT"
grep -Fxq "set org.cinnamon.theme name $CINNAMON_CATPPUCCIN_DEFAULT" "$TMP/settings"
grep -Fxq "set org.cinnamon.desktop.interface gtk-theme $CINNAMON_CATPPUCCIN_DEFAULT" "$TMP/settings"
# Release v1.0.3 uses suffixed theme directories. Prefer the dark variant
# even when a light variant is bundled, and normalize to the stable local name.
rm -r -- "$XDG_DATA_HOME/themes/$CINNAMON_CATPPUCCIN_DEFAULT"
python3 - "$TMP/fixture.zip" "$CINNAMON_CATPPUCCIN_DEFAULT" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as z:
    for variant in ("light", "dark"):
        for f in ("cinnamon/cinnamon.css", "gtk-3.0/gtk.css"):
            z.writestr(sys.argv[2] + "-" + variant + "/" + f, variant)
    z.writestr("README.txt", "release metadata")
PY
cinnamon_theme_fetch cinnamon-catppuccin "$CINNAMON_CATPPUCCIN_DEFAULT"
[[ "$(cat "$XDG_DATA_HOME/themes/$CINNAMON_CATPPUCCIN_DEFAULT/cinnamon/cinnamon.css")" == dark ]]
[[ ! -e "$XDG_DATA_HOME/themes/$CINNAMON_CATPPUCCIN_DEFAULT-light" ]]
[[ ! -e "$XDG_DATA_HOME/themes/$CINNAMON_CATPPUCCIN_DEFAULT-dark" ]]
echo "[OK] Catppuccin: ZIP com variantes dark/light, seleciona somente dark"
# Existing custom names are never silently replaced.
if cinnamon_theme_fetch cinnamon-sweet Unknown; then exit 1; fi
rm -r -- "$XDG_DATA_HOME/themes/$CINNAMON_CATPPUCCIN_DEFAULT"
python3 - "$TMP/fixture.zip" <<'PY'
import sys, zipfile
with zipfile.ZipFile(sys.argv[1], "w") as z:
    z.writestr("../escape", "fixture")
PY
# Execute in independent bash with inherited mocked curl, so errexit is active.
export -f curl
export TMP
if bash -c 'set -Eeuo pipefail; source "$1/lib/core.sh"; source "$1/lib/cinnamon-themes.sh"; cinnamon_theme_fetch cinnamon-catppuccin "$CINNAMON_CATPPUCCIN_DEFAULT"' _ "$ROOT"; then
  echo "[ERRO] ZIP invalido aceito"; exit 1
fi
[[ ! -e "$XDG_DATA_HOME/themes/$CINNAMON_CATPPUCCIN_DEFAULT" ]]
[[ -z "$(find "$XDG_DATA_HOME/themes" -maxdepth 1 -name '.linux-hybrid-theme.*' -print -quit)" ]]
echo "[OK] Cinnamon: instalacao dos dois temas, idempotencia, GTK e rejeicao de ZIP inseguro"
