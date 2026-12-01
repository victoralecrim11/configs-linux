#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/platform.sh"
source "$ROOT/lib/core.sh"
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
  require_cmd dconf; require_cmd gsettings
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
  for key in position alignment icon-size hide-mode zoom-percent zoom-enabled; do
    gsettings range "$dock_schema" "$key" >/dev/null || die "Configuracao Plank indisponivel: $key. Instale Plank pelo perfil premium."
    [[ "$(gsettings writable "$dock_schema" "$key")" == true ]] || die "Configuracao Plank bloqueada: $key"
  done
}
dock_on() {
  require_cmd plank
  gsettings set "$dock_schema" position bottom
  gsettings set "$dock_schema" alignment center
  gsettings set "$dock_schema" icon-size 48
  gsettings set "$dock_schema" hide-mode intelligent
  gsettings set "$dock_schema" zoom-percent 150
  gsettings set "$dock_schema" zoom-enabled true
  mkdir -p "$(dirname "$auto")"
  printf '[Desktop Entry]\nType=Application\nName=Linux Hybrid Plank\nExec=plank\nX-GNOME-Autostart-enabled=true\n' > "$auto"
  if ! pgrep -u "$UID" -x plank >/dev/null; then nohup plank >/dev/null 2>&1 </dev/null & fi
}
dock_off() { rm -f -- "$auto"; pkill -u "$UID" -x plank || true; }
theme_exists() { [[ -d "$HOME/.themes/$1/cinnamon" || -d "${XDG_DATA_HOME:-$HOME/.local/share}/themes/$1/cinnamon" || -d "/usr/share/themes/$1/cinnamon" ]]; }
case "$cmd" in
  listar) (( ${#args[@]} <= 1 )) || { usage; die "Argumentos extras em listar."; }; printf '%s\n' "${profiles[@]}"; exit 0;;
  atual) (( ${#args[@]} == 1 )) || { usage; die "Argumentos extras em atual."; }; if [[ -f "$state/current" ]]; then cat "$state/current"; else echo "Sem perfil registrado"; fi; exit 0;;
  aplicar) if (( ${#args[@]} != 2 )) || ! valid "$name"; then usage; die "Perfil invalido ou argumentos extras: ${name:-<ausente>}. Copie somente um comando."; fi;;
  dock) (( ${#args[@]} == 2 )) && [[ "$name" == on || "$name" == off ]] || die "Use dock on|off.";;
  restaurar) (( ${#args[@]} == 1 )) || die "Argumentos extras em restaurar.";;
  *) die "Use listar|atual|aplicar NOME|dock on|off|restaurar [--dry-run]";;
esac
if (( dry )); then info "SIMULACAO Cinnamon: $cmd $name; sem alteracoes"; exit 0; fi
session
case "$cmd" in
  restaurar) [[ -f "$state/last-backup" ]] || die "Sem backup."; restore "$(cat "$state/last-backup")";;
  dock) if [[ "$name" == on ]]; then dock_preflight; fi; backup; if [[ "$name" == on ]]; then dock_on; else dock_off; fi;;
  aplicar)
    if [[ "$name" == cinnamon-classic ]]; then
      if [[ ! -f "$state/original" ]]; then backup; printf '%s\n' "$name" > "$state/current"; info "Visual atual salvo como original."; exit 0; fi
      backup; restore "$(cat "$state/original")"; printf '%s\n' "$name" > "$state/current"; exit 0
    fi
    theme=""
    case "$name" in
      cinnamon-sweet) theme="${CINNAMON_SWEET_THEME:-Sweet}";;
      cinnamon-catppuccin) theme="${CINNAMON_CATPPUCCIN_THEME:-Catppuccin-Mocha}";;
    esac
    if [[ -n "$theme" ]]; then theme_exists "$theme" || die "Instale o tema Cinnamon '$theme' pelo gerenciador de temas antes de aplicar."; fi
    if [[ "$name" != cinnamon-minimalist ]]; then dock_preflight; fi
    backup
    if [[ "$name" == cinnamon-minimalist ]]; then
      dock_off; gsettings set org.cinnamon desktop-effects false
    else
      gsettings set org.cinnamon desktop-effects true
      # Move apenas o painel unico; preserva applets e layouts multi-monitor.
      panels="$(gsettings get org.cinnamon panels-enabled)"
      panel_pattern="^\\['([0-9]+):([0-9]+):bottom'\\]$"
      if [[ "$panels" =~ $panel_pattern ]]; then
        gsettings set org.cinnamon panels-enabled "['${BASH_REMATCH[1]}:${BASH_REMATCH[2]}:top']"
      else
        info "Painel existente preservado; mova manualmente para cima se necessario."
      fi
      dock_on
      [[ -z "$theme" ]] || gsettings set org.cinnamon.theme name "$theme"
      info "Magic Lamp: instale/ative em Configuracoes > Extensoes (CinnamonMagicLamp@klangman)."
    fi
    printf '%s\n' "$name" > "$state/current"
    ;;
esac
