#!/usr/bin/env bash
# Altera exclusivamente o rotulo dos botoes de janelas nativos do XFCE.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/core.sh"
source "$ROOT/lib/platform.sh"

action="${1:-}"
case "$action" in icons|labels|restore|status) shift ;; *) die "Uso: bash scripts/xfce-taskbar.sh icons|labels|restore|status [--dry-run]" ;; esac
DRY_RUN=0
if [[ "${1:-}" == --dry-run ]]; then DRY_RUN=1; shift; fi
(( $# == 0 )) || die "Argumento desconhecido: $1"
[[ "$(detect_desktop)" == xfce ]] || die "Este recurso e exclusivo do XFCE."
if (( DRY_RUN )); then
  case "$action" in
    icons) info "SIMULACAO: ocultar rotulos dos botoes de janelas (tasklist) XFCE; somente icones." ;;
    labels) info "SIMULACAO: voltar a exibir rotulos dos botoes de janelas XFCE." ;;
    restore) info "SIMULACAO: restaurar os valores originais registrados; sem backup, nenhuma alteracao." ;;
    status) info "SIMULACAO: consultar rotulos dos botoes de janelas XFCE." ;;
  esac
  exit 0
fi
[[ "$EUID" -ne 0 ]] || die "Execute como usuario da sessao XFCE, nunca com sudo."
[[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] &&
  { [[ "${XDG_SESSION_TYPE:-}" == x11 && -n "${DISPLAY:-}" ]] ||
    [[ "${XDG_SESSION_TYPE:-}" == wayland && -n "${WAYLAND_DISPLAY:-}" ]]; } ||
  die "Abra o terminal na sessao grafica XFCE."
require_cmd xfconf-query

channel=xfce4-panel
query() { xfconf-query -c "$channel" "$@"; }
properties="$(query -l)" || die "Nao foi possivel consultar o painel XFCE."
declare -a tasklists=() keys=() previous=()
while IFS= read -r property; do
  [[ "$property" =~ ^/plugins/plugin-[0-9]+$ ]] || continue
  value="$(query -p "$property")" || die "Falha ao consultar $property."
  [[ "$value" == tasklist ]] || continue
  tasklists+=("$property")
done <<< "$properties"
(( ${#tasklists[@]} )) || die "Nenhum plugin nativo 'Botoes de janelas' (tasklist) encontrado; painel preservado."

# Preflight: descobre IDs dinamicamente e confere todos os valores antes
# de qualquer escrita. O padrao documentado no XFCE e show-labels=true.
for plugin in "${tasklists[@]}"; do
  key="$plugin/show-labels"
  if grep -Fxq -- "$key" <<< "$properties"; then
    prev="$(query -p "$key")" || die "Falha ao consultar $key."
    [[ "$prev" == true || "$prev" == false ]] || die "Valor inesperado em $key; painel preservado."
  else
    prev=unset
  fi
  keys+=("$key")
  previous+=("$prev")
done

if [[ "$action" == status ]]; then
  for i in "${!keys[@]}"; do
    case "${previous[i]}" in
      false) info "${tasklists[i]}: somente icones" ;;
      true) info "${tasklists[i]}: icones e rotulos" ;;
      unset) info "${tasklists[i]}: icones e rotulos (padrao XFCE)" ;;
    esac
  done
  exit 0
fi

# Snapshot persistente por usuario, antes de qualquer alteracao por icons.
# Nunca sobrescreve valores originais em uma reinstalacao.
state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/xfce-taskbar"
snapshot="$state/original.tsv"
declare -A originals=()
read_snapshot() {
  local key value extra
  [[ -f "$snapshot" && ! -L "$snapshot" && -s "$snapshot" ]] || die "Backup XFCE ausente ou invalido. Para apenas exibir rotulos (instalacoes antigas): bash install.sh --xfce-taskbar labels."
  while IFS=$'\t' read -r key value extra; do
    [[ "$key" =~ ^/plugins/plugin-[0-9]+/show-labels$ && "$value" =~ ^(true|false|unset)$ && -z "$extra" && -z "${originals[$key]+x}" ]] ||
      die "Backup XFCE invalido; painel preservado."
    originals["$key"]="$value"
  done < "$snapshot"
  (( ${#originals[@]} )) || die "Backup XFCE vazio."
}
if [[ "$action" == icons ]]; then
  umask 077
  mkdir -p -- "$state"
  [[ ! -L "$state" && ! -L "$snapshot" ]] || die "Caminho de backup XFCE inseguro."
  if [[ -e "$snapshot" ]]; then read_snapshot; fi
  temp="$(mktemp "$state/.original.XXXXXXXX")"
  for i in "${!keys[@]}"; do
    key="${keys[i]}"
    if [[ -z "${originals[$key]+x}" ]]; then originals["$key"]="${previous[i]}"; fi
  done
  for key in "${!originals[@]}"; do printf '%s\t%s\n' "$key" "${originals[$key]}"; done | sort > "$temp"
  mv -f -- "$temp" "$snapshot"
  info "Backup original: $snapshot"
elif [[ "$action" == restore ]]; then
  read_snapshot
  # IDs podem ter sido removidos/reutilizados. Nao restaure outro plugin
  # nem aplique um backup incompleto silenciosamente.
  for key in "${!originals[@]}"; do
    [[ "$(query -p "${key%/show-labels}" 2>/dev/null || true)" == tasklist ]] ||
      die "Plugin do backup mudou ou foi removido ($key); painel preservado."
  done
fi

declare -a changed=()
rollback() {
  local i failed=0
  for i in "${changed[@]}"; do
    if [[ "${previous[i]}" == unset ]]; then
      query -p "${keys[i]}" -r >/dev/null || failed=1
    else
      query -p "${keys[i]}" -s "${previous[i]}" >/dev/null || failed=1
    fi
  done
  (( failed == 0 )) || warn "Reversao parcial; confira o painel com status."
}
for i in "${!keys[@]}"; do
  key="${keys[i]}"
  prev="${previous[i]}"
  case "$action" in
    icons) target=false ;;
    labels) target=true ;;
    restore) [[ -n "${originals[$key]+x}" ]] || continue; target="${originals[$key]}" ;;
  esac
  [[ "$prev" != "$target" && ! ( "$action" == labels && "$prev" == unset ) ]] || continue
  # Recheck plugin identity in case the panel was edited while running.
  if [[ "$(query -p "${tasklists[i]}")" != tasklist ]]; then
    rollback
    die "Plugin mudou durante a execucao; operacao interrompida."
  fi
  if [[ "$target" == unset ]]; then
    args=(-p "$key" -r)
  elif [[ "$prev" == unset ]]; then
    args=(-p "$key" -n -t bool -s "$target")
  else
    args=(-p "$key" -s "$target")
  fi
  if ! query "${args[@]}"; then
    rollback
    die "Nao foi possivel configurar $key."
  fi
  changed+=("$i")
  actual="$(query -p "$key" 2>/dev/null || true)"
  if [[ "$target" == unset ]]; then
    if ! props_now="$(query -l)" || grep -Fxq -- "$key" <<< "$props_now"; then
      rollback
      die "Nao foi possivel confirmar a remocao de $key."
    fi
  elif [[ "$actual" != "$target" ]]; then
    rollback
    die "Nao foi possivel confirmar $key."
  fi
done
if [[ "$action" == icons ]]; then
  info "Barra XFCE: somente icones em ${#tasklists[@]} lista(s) de janelas. Sem reiniciar o painel."
elif [[ "$action" == restore ]]; then
  info "Barra XFCE: valores originais restaurados; outros plugins preservados."
else
  info "Barra XFCE: rotulos visiveis em ${#tasklists[@]} lista(s) de janelas."
fi
