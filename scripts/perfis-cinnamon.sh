#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/platform.sh"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/cinnamon-themes.sh"
source "$ROOT/lib/cinnamon-panel.sh"
state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/cinnamon"
auto="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/linux-hybrid-plank.desktop"
dock_schema="net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/"
profiles=(cinnamon-macos cinnamon-sweet cinnamon-catppuccin cinnamon-minimalist cinnamon-classic)
usage() {
  printf '%s\n' 'Uso: bash scripts/perfis-cinnamon.sh aplicar NOME [--dry-run]' \
    '     bash scripts/perfis-cinnamon.sh listar|atual|restaurar' \
    '     bash scripts/perfis-cinnamon.sh dock on|off'
  printf 'Perfis: %s\n' "${profiles[*]}"
}
valid() { local p; for p in "${profiles[@]}"; do [[ "$1" != "$p" ]] || return 0; done; return 1; }
dry=0
args=()
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry=1 ;;
    -h|--help) usage; exit 0 ;;
    --*) die "Opcao desconhecida: $arg" ;;
    *) args+=("$arg") ;;
  esac
done
cmd="${args[0]:-listar}"
# Recupera apenas o formato exato de comando duplicado por copiar/colar.
# Nunca interpreta argumentos como shell nem escolhe um perfil arbitrario.
if [[ "$cmd" == aplicar && "${args[1]:-}" == bash && "${args[2]:-}" == scripts/perfis-cinnamon.sh && "${args[3]:-}" == aplicar && "${#args[@]}" == 5 ]]; then
  warn "Comando duplicado detectado; usando apenas o perfil informado."
  args=(aplicar "${args[4]}")
fi
name="${args[1]:-}"
session() {
  [[ "$EUID" != 0 ]] || die "Execute como usuario normal."
  detect_platform || die "Distro nao suportada."
  [[ "$DISTRO_BACKEND" == lmde || "$DISTRO_BACKEND" == mint ]] || die "Use apenas LMDE 7 ou Mint 22.3."
  [[ "${XDG_CURRENT_DESKTOP:-}" == *[Cc]innamon* && "${XDG_SESSION_TYPE:-}" == x11 && -n "${DISPLAY:-}" && -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] || die "Entre em Cinnamon X11 para usar Plank."
  require_cmd dconf; require_cmd gsettings; require_cmd python3
  gsettings list-keys org.cinnamon >/dev/null || die "Schema Cinnamon indisponivel."
}
backup() {
  mkdir -p -m 700 "$state"
  local b
  b="$(mktemp -d "$state/backup.XXXXXXXX")"
  dconf dump /org/cinnamon/ > "$b/cinnamon"
  dconf dump /net/launchpad/plank/ > "$b/plank"
  if [[ -f "$auto" ]]; then cp -- "$auto" "$b/autostart"; fi
  if [[ -f "$state/current" ]]; then cp -- "$state/current" "$b/current"; fi
  printf '%s\n' "$b" > "$state/last-backup"
  [[ -f "$state/original" ]] || printf '%s\n' "$b" > "$state/original"
}
restore() {
  local b="$1"
  [[ "$b" == "$state"/backup.* && -d "$b" && -f "$b/cinnamon" && -f "$b/plank" ]] || die "Backup indisponivel."
  dconf reset -f /org/cinnamon/
  [[ ! -s "$b/cinnamon" ]] || dconf load /org/cinnamon/ < "$b/cinnamon"
  dconf reset -f /net/launchpad/plank/
  [[ ! -s "$b/plank" ]] || dconf load /net/launchpad/plank/ < "$b/plank"
  if [[ -f "$b/autostart" ]]; then mkdir -p "$(dirname "$auto")"; cp -- "$b/autostart" "$auto"; else rm -f -- "$auto"; fi
  if [[ -f "$b/current" ]]; then cp -- "$b/current" "$state/current"; else rm -f -- "$state/current"; fi
  info "Backup restaurado. Saia e entre na sessao para atualizar a dock."
}
dock_preflight() {
  require_cmd plank
  local key
  for key in position alignment icon-size hide-mode zoom-percent zoom-enabled theme; do
    gsettings range "$dock_schema" "$key" >/dev/null || die "Configuracao Plank indisponivel: $key. Instale Plank pelo perfil premium."
    [[ "$(gsettings writable "$dock_schema" "$key")" == true ]] || die "Configuracao Plank bloqueada: $key"
  done
}
dock_on() {
  local style="${1:-}" size=48 width="" theme_dir theme_name hide_range hide_mode
  dock_overlay=0
  if [[ "$style" == cinnamon-catppuccin ]]; then
    size=36
    # 36 logical pixels on smaller screens, 48 on Full HD. Preserve launchers.
    if command -v xrandr >/dev/null; then
      width="$(xrandr --current 2>/dev/null | awk '/ connected primary / { for(i=1;i<=NF;i++) if($i ~ /^[0-9]+x[0-9]+[+]/){split($i,a,"x");print a[1];exit} }' || true)"
      if [[ "$width" =~ ^[0-9]+$ ]] && (( width >= 1920 )); then size=48; fi
    fi
  fi
  require_cmd plank
  gsettings set "$dock_schema" position bottom
  gsettings set "$dock_schema" alignment center
  gsettings set "$dock_schema" icon-size "$size"
  if [[ "$style" == cinnamon-catppuccin ]]; then
    hide_range="$(gsettings range "$dock_schema" hide-mode)"
    # VirtualBox/VM X11 can lose edge events while the dock is hidden.
    # Keep the dock accessible by default in VMs; preserve auto-hide on hardware.
    hide_mode="${CINNAMON_CATPPUCCIN_HIDE_MODE:-}"
    if [[ -z "$hide_mode" ]]; then
      if command -v systemd-detect-virt >/dev/null && systemd-detect-virt --vm --quiet; then
        hide_mode=none
      else
        hide_mode=auto
      fi
    fi
    case "$hide_mode" in
      none) grep -Fxq "'none'" <<< "$hide_range" || die "Modo visivel Plank indisponivel." ;;
      auto)
        if ! grep -Fxq "'auto'" <<< "$hide_range"; then
          grep -Fxq "'autohide'" <<< "$hide_range" || die "Modo auto-hide Plank indisponivel."
          hide_mode=autohide
        fi ;;
      *) die "CINNAMON_CATPPUCCIN_HIDE_MODE deve ser auto ou none." ;;
    esac
    gsettings set "$dock_schema" hide-mode "$hide_mode"
    [[ "$hide_mode" != none ]] || dock_overlay=1
    info "Visibilidade Catppuccin Plank: $hide_mode"
    if gsettings range "$dock_schema" pressure-reveal >/dev/null 2>&1; then gsettings set "$dock_schema" pressure-reveal false; fi
    if gsettings range "$dock_schema" hide-delay >/dev/null 2>&1; then gsettings set "$dock_schema" hide-delay 700; fi
    if gsettings range "$dock_schema" unhide-delay >/dev/null 2>&1; then gsettings set "$dock_schema" unhide-delay 0; fi
  else
    gsettings set "$dock_schema" hide-mode intelligent
  fi
  gsettings set "$dock_schema" zoom-percent 150
  gsettings set "$dock_schema" zoom-enabled true
  if [[ "$style" == cinnamon-catppuccin ]]; then
    # Content-addressed theme: repair old installed copies without overwriting
    # the user's edited theme or invalidating saved dconf backups.
    theme_name="Linux-Hybrid-Catppuccin-$(sha256sum "$ROOT/assets/plank-catppuccin/dock.theme" | cut -c1-12)"
    theme_dir="${XDG_DATA_HOME:-$HOME/.local/share}/plank/themes/$theme_name"
    [[ ! -L "$theme_dir" ]] || die "Diretorio do tema e um symlink."
    mkdir -p "$theme_dir"
    if [[ ! -e "$theme_dir/dock.theme" && ! -L "$theme_dir/dock.theme" ]]; then
      cp -- "$ROOT/assets/plank-catppuccin/dock.theme" "$theme_dir/dock.theme"
    fi
    # Plank serializes dock.theme with comments on startup. Compare the
    # managed values, not bytes, so repeated application remains idempotent.
    [[ -f "$theme_dir/dock.theme" && ! -L "$theme_dir/dock.theme" ]] || die "Tema gerenciado invalido: $theme_dir"
    python3 - "$ROOT/assets/plank-catppuccin/dock.theme" "$theme_dir/dock.theme" <<'PY_THEME' || die "Tema gerenciado divergente: $theme_dir"
import configparser, sys
expected, installed = (configparser.ConfigParser(interpolation=None) for _ in range(2))
for config, path in zip((expected, installed), sys.argv[1:]):
    with open(path, encoding="utf-8") as file:
        config.read_file(file)
for section in expected.sections():
    for key, value in expected.items(section):
        if installed.get(section, key, fallback=None) != value:
            raise SystemExit(f"Configuracao divergente: {section}.{key}")
PY_THEME
    gsettings set "$dock_schema" theme "$theme_name"
    if gsettings range "$dock_schema" offset >/dev/null 2>&1; then gsettings set "$dock_schema" offset 0; fi
    if gsettings range "$dock_schema" items-alignment >/dev/null 2>&1; then gsettings set "$dock_schema" items-alignment center; fi
  elif [[ "$(gsettings get "$dock_schema" theme)" == "'Linux-Hybrid-Catppuccin"* ]]; then
    gsettings reset "$dock_schema" theme
  fi
  mkdir -p "$(dirname "$auto")"
  local startup=plank
  if (( dock_overlay )); then
    install -m 700 "$ROOT/scripts/plank-overlay-x11.sh" "$state/plank-overlay-x11.sh"
    startup="$(python3 - "$state/plank-overlay-x11.sh" <<'PY_EXEC'
import sys
path = sys.argv[1]
if '\n' in path or '\r' in path:
    raise SystemExit("Invalid autostart path")
arg = ''.join(('\\' + c) if c in '\\\"#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/platform.sh"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/cinnamon-themes.sh"
source "$ROOT/lib/cinnamon-panel.sh"
state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/cinnamon"
auto="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/linux-hybrid-plank.desktop"
dock_schema="net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/"
profiles=(cinnamon-macos cinnamon-sweet cinnamon-catppuccin cinnamon-minimalist cinnamon-classic)
usage() {
  printf '%s\n' 'Uso: bash scripts/perfis-cinnamon.sh aplicar NOME [--dry-run]' \
    '     bash scripts/perfis-cinnamon.sh listar|atual|restaurar' \
    '     bash scripts/perfis-cinnamon.sh dock on|off'
  printf 'Perfis: %s\n' "${profiles[*]}"
}
valid() { local p; for p in "${profiles[@]}"; do [[ "$1" != "$p" ]] || return 0; done; return 1; }
dry=0
args=()
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry=1 ;;
    -h|--help) usage; exit 0 ;;
    --*) die "Opcao desconhecida: $arg" ;;
    *) args+=("$arg") ;;
  esac
done
cmd="${args[0]:-listar}"
# Recupera apenas o formato exato de comando duplicado por copiar/colar.
# Nunca interpreta argumentos como shell nem escolhe um perfil arbitrario.
if [[ "$cmd" == aplicar && "${args[1]:-}" == bash && "${args[2]:-}" == scripts/perfis-cinnamon.sh && "${args[3]:-}" == aplicar && "${#args[@]}" == 5 ]]; then
  warn "Comando duplicado detectado; usando apenas o perfil informado."
  args=(aplicar "${args[4]}")
fi
name="${args[1]:-}"
session() {
  [[ "$EUID" != 0 ]] || die "Execute como usuario normal."
  detect_platform || die "Distro nao suportada."
  [[ "$DISTRO_BACKEND" == lmde || "$DISTRO_BACKEND" == mint ]] || die "Use apenas LMDE 7 ou Mint 22.3."
  [[ "${XDG_CURRENT_DESKTOP:-}" == *[Cc]innamon* && "${XDG_SESSION_TYPE:-}" == x11 && -n "${DISPLAY:-}" && -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] || die "Entre em Cinnamon X11 para usar Plank."
  require_cmd dconf; require_cmd gsettings; require_cmd python3
  gsettings list-keys org.cinnamon >/dev/null || die "Schema Cinnamon indisponivel."
}
backup() {
  mkdir -p -m 700 "$state"
  local b
  b="$(mktemp -d "$state/backup.XXXXXXXX")"
  dconf dump /org/cinnamon/ > "$b/cinnamon"
  dconf dump /net/launchpad/plank/ > "$b/plank"
  if [[ -f "$auto" ]]; then cp -- "$auto" "$b/autostart"; fi
  if [[ -f "$state/current" ]]; then cp -- "$state/current" "$b/current"; fi
  printf '%s\n' "$b" > "$state/last-backup"
  [[ -f "$state/original" ]] || printf '%s\n' "$b" > "$state/original"
}
restore() {
  local b="$1"
  [[ "$b" == "$state"/backup.* && -d "$b" && -f "$b/cinnamon" && -f "$b/plank" ]] || die "Backup indisponivel."
  dconf reset -f /org/cinnamon/
  [[ ! -s "$b/cinnamon" ]] || dconf load /org/cinnamon/ < "$b/cinnamon"
  dconf reset -f /net/launchpad/plank/
  [[ ! -s "$b/plank" ]] || dconf load /net/launchpad/plank/ < "$b/plank"
  if [[ -f "$b/autostart" ]]; then mkdir -p "$(dirname "$auto")"; cp -- "$b/autostart" "$auto"; else rm -f -- "$auto"; fi
  if [[ -f "$b/current" ]]; then cp -- "$b/current" "$state/current"; else rm -f -- "$state/current"; fi
  info "Backup restaurado. Saia e entre na sessao para atualizar a dock."
}
dock_preflight() {
  require_cmd plank
  local key
  for key in position alignment icon-size hide-mode zoom-percent zoom-enabled theme; do
    gsettings range "$dock_schema" "$key" >/dev/null || die "Configuracao Plank indisponivel: $key. Instale Plank pelo perfil premium."
    [[ "$(gsettings writable "$dock_schema" "$key")" == true ]] || die "Configuracao Plank bloqueada: $key"
  done
}
dock_on() {
  local style="${1:-}" size=48 width="" theme_dir theme_name hide_range hide_mode
  dock_overlay=0
  if [[ "$style" == cinnamon-catppuccin ]]; then
    size=36
    # 36 logical pixels on smaller screens, 48 on Full HD. Preserve launchers.
    if command -v xrandr >/dev/null; then
      width="$(xrandr --current 2>/dev/null | awk '/ connected primary / { for(i=1;i<=NF;i++) if($i ~ /^[0-9]+x[0-9]+[+]/){split($i,a,"x");print a[1];exit} }' || true)"
      if [[ "$width" =~ ^[0-9]+$ ]] && (( width >= 1920 )); then size=48; fi
    fi
  fi
  require_cmd plank
  gsettings set "$dock_schema" position bottom
  gsettings set "$dock_schema" alignment center
  gsettings set "$dock_schema" icon-size "$size"
  if [[ "$style" == cinnamon-catppuccin ]]; then
    hide_range="$(gsettings range "$dock_schema" hide-mode)"
    # VirtualBox/VM X11 can lose edge events while the dock is hidden.
    # Keep the dock accessible by default in VMs; preserve auto-hide on hardware.
    hide_mode="${CINNAMON_CATPPUCCIN_HIDE_MODE:-}"
    if [[ -z "$hide_mode" ]]; then
      if command -v systemd-detect-virt >/dev/null && systemd-detect-virt --vm --quiet; then
        hide_mode=none
      else
        hide_mode=auto
      fi
    fi
    case "$hide_mode" in
      none) grep -Fxq "'none'" <<< "$hide_range" || die "Modo visivel Plank indisponivel." ;;
      auto)
        if ! grep -Fxq "'auto'" <<< "$hide_range"; then
          grep -Fxq "'autohide'" <<< "$hide_range" || die "Modo auto-hide Plank indisponivel."
          hide_mode=autohide
        fi ;;
      *) die "CINNAMON_CATPPUCCIN_HIDE_MODE deve ser auto ou none." ;;
    esac
    gsettings set "$dock_schema" hide-mode "$hide_mode"
    [[ "$hide_mode" != none ]] || dock_overlay=1
    info "Visibilidade Catppuccin Plank: $hide_mode"
    if gsettings range "$dock_schema" pressure-reveal >/dev/null 2>&1; then gsettings set "$dock_schema" pressure-reveal false; fi
    if gsettings range "$dock_schema" hide-delay >/dev/null 2>&1; then gsettings set "$dock_schema" hide-delay 700; fi
    if gsettings range "$dock_schema" unhide-delay >/dev/null 2>&1; then gsettings set "$dock_schema" unhide-delay 0; fi
  else
    gsettings set "$dock_schema" hide-mode intelligent
  fi
  gsettings set "$dock_schema" zoom-percent 150
  gsettings set "$dock_schema" zoom-enabled true
  if [[ "$style" == cinnamon-catppuccin ]]; then
    # Content-addressed theme: repair old installed copies without overwriting
    # the user's edited theme or invalidating saved dconf backups.
    theme_name="Linux-Hybrid-Catppuccin-$(sha256sum "$ROOT/assets/plank-catppuccin/dock.theme" | cut -c1-12)"
    theme_dir="${XDG_DATA_HOME:-$HOME/.local/share}/plank/themes/$theme_name"
    [[ ! -L "$theme_dir" ]] || die "Diretorio do tema e um symlink."
    mkdir -p "$theme_dir"
    if [[ ! -e "$theme_dir/dock.theme" && ! -L "$theme_dir/dock.theme" ]]; then
      cp -- "$ROOT/assets/plank-catppuccin/dock.theme" "$theme_dir/dock.theme"
    fi
    # Plank serializes dock.theme with comments on startup. Compare the
    # managed values, not bytes, so repeated application remains idempotent.
    [[ -f "$theme_dir/dock.theme" && ! -L "$theme_dir/dock.theme" ]] || die "Tema gerenciado invalido: $theme_dir"
    python3 - "$ROOT/assets/plank-catppuccin/dock.theme" "$theme_dir/dock.theme" <<'PY_THEME' || die "Tema gerenciado divergente: $theme_dir"
import configparser, sys
expected, installed = (configparser.ConfigParser(interpolation=None) for _ in range(2))
for config, path in zip((expected, installed), sys.argv[1:]):
    with open(path, encoding="utf-8") as file:
        config.read_file(file)
for section in expected.sections():
    for key, value in expected.items(section):
        if installed.get(section, key, fallback=None) != value:
            raise SystemExit(f"Configuracao divergente: {section}.{key}")
PY_THEME
    gsettings set "$dock_schema" theme "$theme_name"
    if gsettings range "$dock_schema" offset >/dev/null 2>&1; then gsettings set "$dock_schema" offset 0; fi
    if gsettings range "$dock_schema" items-alignment >/dev/null 2>&1; then gsettings set "$dock_schema" items-alignment center; fi
  elif [[ "$(gsettings get "$dock_schema" theme)" == "'Linux-Hybrid-Catppuccin"* ]]; then
    gsettings reset "$dock_schema" theme
  fi
  mkdir -p "$(dirname "$auto")"
' else c for c in path)
print('bash "' + arg.replace('\\', '\\\\').replace('%', '%%') + '" --start')
PY_EXEC
)"
  fi
  printf '[Desktop Entry]\nType=Application\nName=Linux Hybrid Plank\nExec=%s\nX-GNOME-Autostart-enabled=true\n' "$startup" > "$auto"
  if [[ "$style" != cinnamon-catppuccin ]] && ! pgrep -u "$UID" -x plank >/dev/null; then nohup plank >/dev/null 2>&1 </dev/null & fi
}
# Restart after Cinnamon panel and GTK theme changes, not while they are in flight.
dock_restart_catppuccin() {
  local i plank_log="$state/plank.log"
  if pgrep -u "$UID" -x plank >/dev/null; then
    pkill -u "$UID" -x plank || true
    for i in {1..20}; do
      pgrep -u "$UID" -x plank >/dev/null || break
      sleep 0.15
    done
    if pgrep -u "$UID" -x plank >/dev/null; then
      die "Plank nao encerrou; confira outras entradas de autostart."
    fi
  fi
  nohup plank > "$plank_log" 2>&1 </dev/null &
  for i in {1..20}; do
    sleep 0.15
    if pgrep -u "$UID" -x plank >/dev/null; then
      if (( ${dock_overlay:-0} )); then
        bash "$state/plank-overlay-x11.sh" --apply || warn "Nao foi possivel liberar a area reservada do Plank. Verifique wmctrl e xprop."
      fi
      info "Plank reiniciado; log: $plank_log"
      return 0
    fi
  done
  die "Plank nao iniciou; consulte $plank_log"
}
dock_off() { rm -f -- "$auto"; pkill -u "$UID" -x plank || true; }
case "$cmd" in
  listar) (( ${#args[@]} <= 1 )) || { usage; die "Argumentos extras em listar."; }; printf '%s\n' "${profiles[@]}"; exit 0;;
  atual) (( ${#args[@]} == 1 )) || { usage; die "Argumentos extras em atual."; }; if [[ -f "$state/current" ]]; then cat "$state/current"; else echo "Sem perfil registrado"; fi; exit 0;;
  aplicar) if (( ${#args[@]} != 2 )) || ! valid "$name"; then usage; die "Perfil invalido ou argumentos extras: ${name:-<ausente>}. Copie somente um comando."; fi;;
  dock) (( ${#args[@]} == 2 )) && [[ "$name" == on || "$name" == off ]] || die "Use dock on|off.";;
  restaurar) (( ${#args[@]} == 1 )) || die "Argumentos extras em restaurar.";;
  *) die "Use listar|atual|aplicar NOME|dock on|off|restaurar [--dry-run]";;
esac
if (( dry )); then
  info "SIMULACAO Cinnamon: $cmd $name; sem alteracoes"
  if [[ "$cmd" == aplicar && ( "$name" == cinnamon-sweet || "$name" == cinnamon-catppuccin ) ]]; then
    info "Tema: $(cinnamon_theme_name "$name"); instala se ausente, sem sudo."
    [[ "$name" != cinnamon-catppuccin ]] || info "Catppuccin: dock central 36-48px, tema Mocha translucido, painel superior 28px auto-oculto."
  fi
  exit 0
fi
session
case "$cmd" in
  restaurar) [[ -f "$state/last-backup" ]] || die "Sem backup."; restore "$(cat "$state/last-backup")";;
  dock) if [[ "$name" == on ]]; then dock_preflight; fi; backup
    if [[ "$name" == on ]]; then
      style="$(cat "$state/current" 2>/dev/null || true)"
      compact=0; [[ "$style" != cinnamon-catppuccin ]] || compact=1
      dock_on "$style"; cinnamon_panel_for_dock on "$compact"
      if [[ "$style" == cinnamon-catppuccin ]]; then dock_restart_catppuccin; fi
    else cinnamon_panel_for_dock off; dock_off; fi;;
  aplicar)
    if [[ "$name" == cinnamon-classic ]]; then
      if [[ ! -f "$state/original" ]]; then backup; gsettings set org.cinnamon.desktop.wm.preferences button-layout ":minimize,maximize,close"; printf '%s\n' "$name" > "$state/current"; info "Visual atual salvo como original."; exit 0; fi
      backup; restore "$(cat "$state/original")"; gsettings set org.cinnamon.desktop.wm.preferences button-layout ":minimize,maximize,close"; printf '%s\n' "$name" > "$state/current"; bash "$ROOT/scripts/atalhos-windows-cinnamon.sh" --apply || warn "Confira os atalhos."; exit 0
    fi
    theme=""
    if [[ "$name" != cinnamon-minimalist ]]; then dock_preflight; fi
    case "$name" in
      cinnamon-sweet|cinnamon-catppuccin)
        theme="$(cinnamon_theme_name "$name")"
        cinnamon_theme_fetch "$name" "$theme"
        ;;
    esac
    backup
    if [[ "$name" == cinnamon-minimalist ]]; then
      cinnamon_panel_for_dock off; dock_off; gsettings set org.cinnamon desktop-effects false
    else
      gsettings set org.cinnamon desktop-effects true
      compact=0; [[ "$name" != cinnamon-catppuccin ]] || compact=1
      dock_on "$name"
      cinnamon_panel_for_dock on "$compact"
      [[ -z "$theme" ]] || cinnamon_theme_apply "$theme"
      if [[ "$name" == cinnamon-catppuccin ]]; then
        cinnamon_catppuccin_details
        dock_restart_catppuccin
      fi
      info "Magic Lamp: instale/ative em Configuracoes > Extensoes (CinnamonMagicLamp@klangman)."
    fi
    gsettings set org.cinnamon.desktop.wm.preferences button-layout ":minimize,maximize,close"
    printf '%s\n' "$name" > "$state/current"
    bash "$ROOT/scripts/atalhos-windows-cinnamon.sh" --apply || warn "Confira os atalhos nas configuracoes do Cinnamon."
    ;;
esac
