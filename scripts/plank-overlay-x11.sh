#!/usr/bin/env bash
# Ajusta o overlay/área reservada do Plank em X11 para contornar falhas de exibição em VMs.
# Login launcher and one-shot X11 overlay for the selected Cinnamon dock.
# No watcher, system service, or polling after startup.
set -Eeuo pipefail
schema='net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/'
mode="${1:---apply}"
[[ "$mode" == --apply || "$mode" == --start ]] || exit 2
[[ "${XDG_SESSION_TYPE:-}" == x11 ]] || exit 0

# Aplica o overlay apenas com a dock Catppuccin no modo visível, quando a correção é necessária.
overlay_needed() {
  [[ "$(gsettings get "$schema" hide-mode 2>/dev/null || true)" == "'none'" &&
     "$(gsettings get "$schema" theme 2>/dev/null || true)" == "'Linux-Hybrid-Catppuccin"* ]]
}

if [[ "$mode" == --start ]]; then
  # OnlyShowIn in the desktop entry is the first guard; check again here.
  desktop="${XDG_CURRENT_DESKTOP:-}"
  # Seleciona a implementação aplicável ao valor de ":${desktop,,}:"; os demais casos seguem os seus
  # próprios caminhos.
  case ":${desktop,,}:" in
    *:x-cinnamon:*|*:cinnamon:*) ;;
    *) exit 0 ;;
  esac
  [[ -n "${DISPLAY:-}" ]] || exit 0
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v plank >/dev/null || exit 1
  # No repeated instances; the auxiliary overlay exits after a bounded wait.
  if ! pgrep -u "$UID" -x plank >/dev/null; then
    # Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
    logdir="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/cinnamon"
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p -m 700 "$logdir"
    # Substitui o processo atual pela ferramenta delegada; repassa seus argumentos e código de
    # saída.
    exec > "$logdir/plank-login.log" 2>&1
    if overlay_needed; then
      bash "${BASH_SOURCE[0]}" --apply &
    fi
    # Keep the actual Plank process as the session's launched application.
    exec plank
  fi
fi
overlay_needed || exit 0
# Percorre os itens disponíveis, usando cmd como o elemento corrente de cada iteração.
for cmd in wmctrl xprop; do
  command -v "$cmd" >/dev/null || { echo "Plank overlay: falta $cmd" >&2; exit 1; }
done
# Percorre os itens disponíveis, usando i como o elemento corrente de cada iteração.
for i in {1..30}; do
  # Carrega a saída da consulta em array para preservar um item por linha.
  mapfile -t ids < <(wmctrl -lx | awk 'tolower($3)=="plank.plank" {print $1}')
  if (( ${#ids[@]} == 1 )) && [[ "${ids[0]}" =~ ^0x[0-9a-fA-F]+$ ]] &&
     xprop -id "${ids[0]}" _NET_WM_WINDOW_TYPE | grep -q '_NET_WM_WINDOW_TYPE_DOCK'; then
    # Wait for the mapped dock to publish its strut, then release it.
    sleep 0.3
    xprop -id "${ids[0]}" -remove _NET_WM_STRUT_PARTIAL -remove _NET_WM_STRUT
    exit 0
  fi
  sleep 0.2
done
echo 'Plank overlay: janela unica da dock nao localizada.' >&2
exit 1
