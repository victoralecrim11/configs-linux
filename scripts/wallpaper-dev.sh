#!/usr/bin/env bash
# Wallpaper do Dev Fullstack: usa o recurso local, sem downloads nem pacotes adicionais.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/cinnamon-wallpaper.sh"
action="${1:---apply}"
case "$action" in
  --help|-h) printf '%s\n' 'Uso: bash scripts/wallpaper-dev.sh [--apply|--dry-run|--restore]'; exit 0 ;;
  --apply|--dry-run|--restore) ;;
  *) die "Opcao invalida. Use --help." ;;
esac
(( $# <= 1 )) || die "Use apenas uma opcao."
asset="$ROOT/assets/dev-fullstack-wallpaper.png"
data="${XDG_DATA_HOME:-$HOME/.local/share}/backgrounds/configs-linux"
image="$data/dev-fullstack-wallpaper.png"
state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/wallpaper-dev"
if [[ "$action" == --dry-run ]]; then
  [[ -s "$asset" ]] || die "Wallpaper local ausente."
  info "SIMULACAO: $asset -> $image; aplica no Cinnamon X11, KDE Plasma Wayland ou XFCE com sessao valida."
  exit 0
fi
[[ "$EUID" -ne 0 ]] || die "Execute como usuario normal, sem sudo."
[[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] || die "Abra um terminal na sessao grafica."
# Restauracao especifica do wallpaper Cinnamon; nao toca nos demais ajustes do desktop.
if [[ "$action" == --restore ]]; then
  cinnamon_session_ok || die "Restore especifico disponivel no Cinnamon X11; outros desktops usam seus backups nativos."
  require_cmd dconf
  backup="$state/cinnamon-background.dconf"
  [[ -f "$backup" && ! -L "$backup" ]] || die "Backup do wallpaper Cinnamon ausente."
  current="$(mktemp "$state/restore.XXXXXXXX")"
  trap 'rm -f -- "$current"' EXIT
  dconf dump /org/cinnamon/desktop/background/ > "$current"
  if ! (dconf reset -f /org/cinnamon/desktop/background/ && dconf load /org/cinnamon/desktop/background/ < "$backup"); then
    dconf reset -f /org/cinnamon/desktop/background/ && dconf load /org/cinnamon/desktop/background/ < "$current" || warn "Rollback do restore parcial."
    die "Falha ao restaurar wallpaper anterior."
  fi
  info "Wallpaper Cinnamon anterior restaurado."
  exit 0
fi
# Antes de copiar o arquivo, verifica a sessao e os comandos necessarios.
desktop=other
if cinnamon_session_ok; then
  desktop=cinnamon
  require_cmd gsettings
  require_cmd dconf
  require_cmd python3
elif kde_wayland_session_ok; then
  desktop=kde
  require_cmd plasma-apply-wallpaperimage
elif [[ "${XDG_CURRENT_DESKTOP:-}" == *[Xx][Ff][Cc][Ee]* && -n "${DISPLAY:-}" ]]; then
  desktop=xfce
  require_cmd xfconf-query
  properties="$(xfconf-query -c xfce4-desktop -l)"
  mapfile -t targets < <(printf '%s\n' "$properties" | grep -E '^/backdrop/screen[0-9]+/monitor[^/]+/workspace[0-9]+/last-image$' || true)
  (( ${#targets[@]} )) || die "Nenhum fundo XFCE configurado; altere uma imagem pelo desktop e tente novamente."
else
  die "Sessao grafica nao suportada; wallpaper atual preservado."
fi
[[ -s "$asset" && -r "$asset" ]] || die "Wallpaper local ausente."
# Mantem a imagem em uma pasta permanente do HOME, mesmo se o clone for removido.
umask 077
mkdir -p -- "$data" "$state"
[[ ! -L "$image" ]] || die "Destino do wallpaper e link simbolico."
if [[ ! -f "$image" ]] || ! cmp -s -- "$asset" "$image"; then
  tmp="$(mktemp "$data/.wallpaper.XXXXXXXX")"
  trap 'rm -f -- "$tmp"' EXIT
  cp -- "$asset" "$tmp"
  mv -f -- "$tmp" "$image"
  trap - EXIT
fi
case "$desktop" in
  cinnamon)
    # Salva os valores anteriores antes de escrever, inclusive lista por monitor e slideshow.
    snapshot="$(mktemp "$state/cinnamon.XXXXXXXX")"
    trap 'rm -f -- "$snapshot"' EXIT
    dconf dump /org/cinnamon/desktop/background/ > "$snapshot"
    backup="$state/cinnamon-background.dconf"
    [[ ! -L "$backup" ]] || die "Backup do wallpaper e link simbolico."
    if [[ ! -e "$backup" ]]; then cp -- "$snapshot" "$backup"; fi
    if ! cinnamon_wallpaper_apply "$image"; then
      dconf reset -f /org/cinnamon/desktop/background/ && dconf load /org/cinnamon/desktop/background/ < "$snapshot" ||
        warn "Restauracao automatica parcial; backup: $backup"
      die "Falha ao aplicar wallpaper Cinnamon."
    fi
    ;;
  kde)
    # CLI do Plasma altera somente a area de trabalho, nao a tela de bloqueio.
    plasma-apply-wallpaperimage "$image"
    ;;
  xfce)
    # Salva caminhos existentes antes de alterar; nao cria monitores/workspaces ficticios.
    snapshot="$(mktemp "$state/xfce.XXXXXXXX")"
    for prop in "${targets[@]}"; do
      old="$(xfconf-query -c xfce4-desktop -p "$prop")"
      printf '%s\t%s\n' "$prop" "$old" >> "$snapshot"
    done
    for prop in "${targets[@]}"; do
      if ! xfconf-query -c xfce4-desktop -p "$prop" -s "$image"; then
        while IFS=$'\t' read -r key value; do
          xfconf-query -c xfce4-desktop -p "$key" -s "$value" || warn "Falha de rollback: $key"
        done < "$snapshot"
        die "Falha ao aplicar wallpaper XFCE. Backup: $snapshot"
      fi
    done
    info "Caminhos anteriores XFCE: $snapshot"
    ;;
esac
info "Wallpaper Dev Fullstack aplicado: $image"
