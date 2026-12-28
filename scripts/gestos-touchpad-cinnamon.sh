#!/usr/bin/env bash
# Configura gestos nativos do Cinnamon com backups específicos e valida a disponibilidade dos
# bindings.
# Gestos por usuario, somente Cinnamon X11 com suporte nativo.
set -Eeuo pipefail
schema=org.cinnamon.gestures
module="${CINNAMON_GESTURE_MODULE:-/usr/share/cinnamon/cinnamon-settings/modules/cs_gestures.py}"
mode="${1:---dry-run}"
# Mostra informação sobre o andamento dos gestos.
say() { printf '%s\n' "$*"; }
# Informa erro e encerra com código não zero.
fail() { say "$*" >&2; exit 1; }
# Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
[[ $# -le 1 ]] || fail "Uso: $0 --dry-run|--supported|--apply|--verify"
# Seleciona a implementação aplicável ao valor de "$mode"; os demais casos seguem os seus próprios
# caminhos.
case "$mode" in --dry-run|--supported|--apply|--verify) ;; *) fail "Uso: $0 --dry-run|--supported|--apply|--verify" ;; esac
keys=(swipe-left-3 swipe-right-3 swipe-up-3 swipe-down-3 swipe-left-4 swipe-right-4 swipe-up-4 enabled)
if [[ "$mode" == --dry-run ]]; then
  say "Cinnamon X11: 3 dedos esquerda/direita = janelas; cima = visao geral; baixo = mostrar desktop."
  say "4 dedos esquerda/direita = aba anterior/proxima; cima = areas de trabalho."
  say "Dependencias: Touchégg (daemon ativo), xdotool; backup por usuario antes de aplicar."
  exit 0
fi
# Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
[[ "$EUID" != 0 ]] || fail "Execute como usuario da sessao, sem sudo."
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
desktop="${XDG_CURRENT_DESKTOP:-}"
# Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
[[ "${desktop,,}" == *cinnamon* && "${XDG_SESSION_TYPE:-}" == x11 ]] || fail "Gestos personalizados suportados apenas no Cinnamon X11; outras sessoes preservadas."
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
command -v gsettings >/dev/null || fail "GSettings indisponivel."
# O formato dos bindings mudou entre versoes. Nao gravar valores desconhecidos.
# Consultar o codigo instalado do proprio painel, sem alterar arquivos do sistema.
[[ -r "$module" ]] || fail "Painel de gestos Cinnamon indisponivel."
grep -Fq 'return f"{action}::{phase}"' "$module" || fail "Formato de gestos Cinnamon nao reconhecido; configure manualmente no painel."
# Percorre os itens disponíveis, usando action como o elemento corrente de cada iteração.
for action in EXEC TOGGLE_OVERVIEW TOGGLE_DESKTOP TOGGLE_EXPO; do
  grep -Fq "\"$action\"" "$module" || fail "Acao Cinnamon indisponivel: $action"
done
available="$(gsettings list-keys "$schema")" || fail "Schema de gestos indisponivel."
# Percorre os itens disponíveis, usando key como o elemento corrente de cada iteração.
for key in "${keys[@]}"; do
  grep -Fxq "$key" <<< "$available" || fail "Gestos: chave indisponivel: $key"
done
[[ "$mode" != --supported ]] || exit 0
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
command -v xdotool >/dev/null || fail "Instale xdotool pelo gerenciador de pacotes da distro."
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
command -v touchegg >/dev/null || fail "Instale touchegg pelo gerenciador de pacotes da distro."
# Consulta ou altera somente a unidade systemd explicitamente indicada.
systemctl is-active --quiet touchegg.service || fail "Touchégg nao esta ativo; verifique systemctl status touchegg.service."
# Nas versoes com seletor continuo, usar a acao nativa. Nas demais que
# reconhecem o formato atual, usar Alt+Tab apenas no X11.
left='EXEC::xdotool key --clearmodifiers Alt+Shift+Tab::end'
right='EXEC::xdotool key --clearmodifiers Alt+Tab::end'
overview='TOGGLE_OVERVIEW::end'
expo='TOGGLE_EXPO::end'
if grep -Fq '::follow' "$module"; then
  overview='TOGGLE_OVERVIEW::follow'
  expo='TOGGLE_EXPO::follow'
  if grep -Fq '"SWITCH_WINDOWS"' "$module"; then
    left='SWITCH_WINDOWS::follow'
    right="$left"
  fi
fi
values=("$left" "$right" "$overview" 'TOGGLE_DESKTOP::end'
        'EXEC::xdotool key --clearmodifiers ctrl+shift+Tab::end'
        'EXEC::xdotool key --clearmodifiers ctrl+Tab::end' "$expo" true)
# Lista as configurações de gesto esperadas neste desktop.
expected() { if [[ "$1" == enabled ]]; then say "$2"; else printf "'%s'\n" "$2"; fi; }
# Compara as configurações observadas com as esperadas sem aplicar alterações.
verify() {
  local i actual want failed=0
  # Percorre os itens disponíveis, usando i como o elemento corrente de cada iteração.
  for i in "${!keys[@]}"; do
    actual="$(gsettings get "$schema" "${keys[i]}")" || return 1
    want="$(expected "${keys[i]}" "${values[i]}")"
    if [[ "$actual" != "$want" ]]; then say "Pendente: ${keys[i]} = $actual" >&2; failed=1; fi
  done
  (( failed == 0 ))
}
if [[ "$mode" == --verify ]]; then verify && say "Gestos Cinnamon: configuracao verificada (8/8)."; exit; fi
if verify 2>/dev/null; then say "Gestos Cinnamon ja configurados."; exit 0; fi
# Percorre os itens disponíveis, usando key como o elemento corrente de cada iteração.
for key in "${keys[@]}"; do
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$(gsettings writable "$schema" "$key")" == true ]] || fail "Chave bloqueada: $key"
done
# Snapshot apenas das chaves gerenciadas; preserve configuracoes nao relacionadas.
umask 077
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/gestos-touchpad"
# Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
mkdir -p "$state"
# Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
backup="$(mktemp -d "$state/backup-XXXXXXXX")"
{
  say '#!/usr/bin/env bash'
  say 'set -Eeuo pipefail'
  # Percorre os itens disponíveis, usando key como o elemento corrente de cada iteração.
  for key in "${keys[@]}"; do
    old="$(gsettings get "$schema" "$key")"
    printf 'gsettings set %q %q %q\n' "$schema" "$key" "$old"
  done
} > "$backup/restore.sh"
say "Backup: $backup/restore.sh"
# Recupera os valores anteriores conhecidos se uma etapa falhar.
rollback() {
  if ! bash "$backup/restore.sh"; then say "Falha ao restaurar; confira $backup/restore.sh" >&2; fi
}
# Percorre os itens disponíveis, usando i como o elemento corrente de cada iteração.
for i in "${!keys[@]}"; do
  if ! gsettings set "$schema" "${keys[i]}" "$(expected "${keys[i]}" "${values[i]}")"; then
    rollback
    fail "Falha ao aplicar ${keys[i]}; restauracao tentada."
  fi
done
if ! verify; then rollback; fail "Falha na verificacao; restauracao tentada."; fi
say "Gestos Cinnamon: configuracao verificada (8/8)."
