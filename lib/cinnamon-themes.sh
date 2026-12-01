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
import shutil, stat, sys, zipfile
from pathlib import Path, PurePosixPath
archive, dest, name = sys.argv[1:]
with zipfile.ZipFile(archive) as z:
    members = z.infolist()
    if not members or sum(m.file_size for m in members) > 256 * 1024 * 1024:
        raise SystemExit("Arquivo de tema vazio ou grande demais.")
    files = {}
    for m in members:
        p = PurePosixPath(m.filename)
        mode = stat.S_IFMT(m.external_attr >> 16)
        if (not p.parts or p.is_absolute() or ".." in p.parts or "\\" in m.filename
                or ":" in p.parts[0] or mode not in (0, stat.S_IFREG, stat.S_IFDIR)):
            raise SystemExit(f"Caminho ou tipo inseguro no ZIP: {m.filename!r}")
        if m.is_dir():
            continue
        if p in files:
            raise SystemExit(f"Arquivo duplicado no ZIP: {m.filename!r}")
        files[p] = m
    # Official release bundles can use -dark/-light directories. Discover
    # actual theme roots by their required Cinnamon and GTK3 files.
    roots = {p.parent.parent for p, m in files.items()
             if p.parts[-2:] == ("cinnamon", "cinnamon.css") and m.file_size
             and (g := files.get(p.parent.parent / "gtk-3.0/gtk.css")) and g.file_size}
    dark = [r for r in roots if r.name.lower() == (name + "-dark").lower()]
    exact = [r for r in roots if r.name == name]
    other_dark = [r for r in roots if r.name.lower().endswith("-dark")]
    if len(dark) == 1:
        root = dark[0]
    elif len(exact) == 1 and not dark:
        root = exact[0]
    elif len(other_dark) == 1 and not dark:
        root = other_dark[0]
    elif len(roots) == 1 and not next(iter(roots)).name.lower().endswith("-light"):
        root = next(iter(roots))
    else:
        raise SystemExit("Tema Cinnamon/GTK3 escuro ausente ou ambiguo no ZIP: " +
                         ", ".join(sorted(str(r) for r in roots)))
    print(f"[INFO] Variante Catppuccin selecionada: {root}")
    # Normalize to our stable local theme name, extracting only the chosen
    # variant into fresh staging. No symlinks or absolute paths are accepted.
    target = Path(dest) / name
    target.mkdir()
    for p, m in files.items():
        if not p.is_relative_to(root):
            continue
        out = target / p.relative_to(root)
        out.parent.mkdir(parents=True, exist_ok=True)
        with z.open(m) as source, out.open("xb") as sink:
            shutil.copyfileobj(source, sink)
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
