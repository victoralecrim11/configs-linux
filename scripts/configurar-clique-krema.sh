#!/usr/bin/env bash
# Configura o comportamento de clique da Krema para minimizar/restaurar e mantém backup.
# Cliques na Krema: minimizar a janela ativa e restaurar ao clicar novamente.
# Funciona independentemente do perfil de instalacao ou tema visual KDE.
set -Eeuo pipefail

mode="${1:---apply}"
# Seleciona a implementação aplicável ao valor de "$mode"; os demais casos seguem os seus próprios
# caminhos.
case "$mode" in
  --apply|--status) ;;
  *) printf 'Uso: bash scripts/configurar-clique-krema.sh [--apply|--status]\n' >&2; exit 2 ;;
esac
[[ "$EUID" -ne 0 ]] || { printf 'Execute como usuario normal, sem sudo.\n' >&2; exit 1; }

# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}"
config_file="$config_dir/kremarc"
# Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
if [[ -L "$config_file" ]]; then
  printf 'ERRO: kremarc e um link simbolico; nao sera modificado.\n' >&2
  exit 1
fi
if [[ "$mode" == --status ]]; then
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if ! command -v kreadconfig6 >/dev/null 2>&1; then
    printf 'kreadconfig6 nao esta disponivel.\n' >&2; exit 1
  fi
  printf 'SingleWindowClickAction=%s (esperado 1)\n' "$(kreadconfig6 --file kremarc --group General --key SingleWindowClickAction 2>/dev/null || true)"
  printf 'GroupedWindowClickAction=%s (esperado 2)\n' "$(kreadconfig6 --file kremarc --group General --key GroupedWindowClickAction 2>/dev/null || true)"
  exit 0
fi
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
command -v kwriteconfig6 >/dev/null 2>&1 || {
  printf 'AVISO: kwriteconfig6 nao encontrado; configuracao Krema nao aplicada.\n' >&2
  exit 1
}
# Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
mkdir -p -- "$config_dir"
# Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
if [[ -e "$config_file" && ! -f "$config_file" ]]; then
  printf 'ERRO: kremarc nao e um arquivo regular.\n' >&2
  exit 1
fi

# Krema mantem configuracao em memoria. Encerrar antes de escrever evita que
# ela sobrescreva os novos valores ao salvar preferencias no encerramento.
was_running=0
# Confere se a dependência/componente já existe antes de escolher a próxima ação.
if command -v pgrep >/dev/null 2>&1 && pgrep -x -u "$(id -u)" krema >/dev/null 2>&1; then
  was_running=1
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if ! command -v pkill >/dev/null 2>&1; then
    printf 'ERRO: Krema ativa mas pkill indisponivel; tente apos encerrar a dock.\n' >&2
    exit 1
  fi
  pkill -x -u "$(id -u)" krema || {
    printf 'ERRO: nao foi possivel encerrar Krema para salvar as opcoes.\n' >&2
    exit 1
  }
  for (( attempt=0; attempt<40; attempt++ )); do
    pgrep -x -u "$(id -u)" krema >/dev/null 2>&1 || break
    sleep 0.1
  done
  if pgrep -x -u "$(id -u)" krema >/dev/null 2>&1; then
    printf 'ERRO: Krema ainda esta ativa; nenhuma configuracao foi escrita.\n' >&2
    exit 1
  fi
fi
# Recarrega o componente somente quando necessário para aplicar a alteração.
restart_if_needed() {
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if (( was_running )) && command -v krema >/dev/null 2>&1; then
    (nohup krema >/dev/null 2>&1 </dev/null &)
    printf 'Krema reiniciada para aplicar o comportamento de clique.\n'
  fi
}
# Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
trap restart_if_needed EXIT

# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/backups"
# Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
mkdir -p -m 700 -- "$state_dir"
# Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
if [[ -f "$config_file" ]]; then
  backup="$state_dir/kremarc-pre-clique-$(date +%Y%m%d-%H%M%S)-$$.bak"
  # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
  cp -p -- "$config_file" "$backup"
  printf 'Backup: %s\n' "$backup"
fi
# Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
kwriteconfig6 --file kremarc --group General --key SingleWindowClickAction --type int 1
# Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
kwriteconfig6 --file kremarc --group General --key GroupedWindowClickAction --type int 2
printf 'Krema: clique na janela ativa minimiza; clique novamente restaura.\n'
