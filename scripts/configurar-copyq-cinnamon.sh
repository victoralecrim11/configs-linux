#!/usr/bin/env bash
# Configura e verifica o CopyQ no Cinnamon X11, seu autostart e o histórico de área de
# transferência.
# Gerenciador local de historico: Cinnamon X11, apenas usuario da sessao.
set -Eeuo pipefail
mode="${1:---dry-run}"
# Seleciona a implementação aplicável ao valor de "$mode"; os demais casos seguem os seus próprios
# caminhos.
case "$mode" in --dry-run|--apply|--verify) ;; *) echo "Uso: $0 --dry-run|--apply|--verify" >&2; exit 2;; esac
if [[ "$mode" == --dry-run ]]; then
  echo "CopyQ: historico local, inicio automatico no Cinnamon X11; Win+V -> copyq menu."
  exit 0
fi
# Informa erro e encerra com código não zero.
fail() { printf '%s\n' "$*" >&2; exit 1; }
[[ "$EUID" != 0 && "${XDG_CURRENT_DESKTOP:-}" == *[Cc]innamon* && "${XDG_SESSION_TYPE:-}" == x11 && -n "${DBUS_SESSION_BUS_ADDRESS:-}" && -n "${DISPLAY:-}" ]] ||
  fail "Execute na sessao grafica Cinnamon X11, sem sudo."
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
command -v copyq >/dev/null || fail "CopyQ ausente; instale o pacote copyq da distribuicao."
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
autostart="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/copyq.desktop"
# Nao sobrescrever o arquivo do usuario (inclusive se desativado por ele).
# Verifica se a entrada de início automático corresponde à configuração gerenciada.
autostart_ok() {
  [[ -f "$autostart" && ! -L "$autostart" ]] &&
    grep -Eq '^Exec=(/usr/bin/)?copyq[[:space:]]*$' "$autostart" &&
    ! grep -Eiq '^(Hidden=true|X-GNOME-Autostart-enabled=false|X-GNOME-Autostart-enabled=0)' "$autostart"
}
# Verifica se o processo CopyQ está ativo na sessão corrente.
running() { timeout 3s copyq eval '1' >/dev/null 2>&1; }
# Consulta o estado observado do monitoramento CopyQ.
monitoring() { timeout 3s copyq eval 'if (!monitoring()) throw "Clipboard monitoring disabled";' >/dev/null 2>&1; }
if [[ "$mode" == --apply ]]; then
  if ! running; then
    # Nao habilitar autostart de um segundo gerenciador concorrente.
    for app in clipit parcellite xfce4-clipman gpaste-daemon; do
      if pgrep -u "$UID" -x "$app" >/dev/null 2>&1; then
        fail "Outro gerenciador de clipboard esta ativo ($app); nao iniciando CopyQ."
      fi
    done
  fi
  # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
  if [[ ! -e "$autostart" && ! -L "$autostart" ]]; then
    # Restringe as permissões padrão de arquivos de estado criados pelo processo.
    umask 077
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p "$(dirname "$autostart")"
    (
      # Ativa as opções de tratamento de erro do Bash indicadas; preserve esta configuração ao
      # alterar o fluxo.
      set -o noclobber
      cat > "$autostart" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=CopyQ
Comment=Historico local da area de transferencia
Exec=copyq
TryExec=copyq
OnlyShowIn=X-Cinnamon;Cinnamon;
X-GNOME-Autostart-enabled=true
DESKTOP
    ) || fail "Nao foi possivel criar o autostart; arquivo existente preservado."
  fi
  autostart_ok || fail "Autostart CopyQ personalizado/desativado preservado; confira Aplicativos de Sessao."
  if ! running; then
    nohup copyq </dev/null >/dev/null 2>&1 &
    for ((i=0; i<10; i++)); do
      if running; then break; fi
      sleep 0.5
    done
  fi
fi
autostart_ok || fail "Autostart CopyQ ausente ou desativado."
running || fail "CopyQ nao esta em execucao."
monitoring || fail "Historico desativado no CopyQ; preferencia preservada."
echo "[OK] CopyQ: autostart e monitoramento ativos (sem ler o clipboard)."
