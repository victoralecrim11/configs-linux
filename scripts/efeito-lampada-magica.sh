#!/usr/bin/env bash
# Seleciona o efeito de minimização Magic Lamp no KWin sem reiniciar a sessão inteira.
# Ativa o efeito Magic Lamp nativo do KWin/Plasma 6.
# Execute como usuario da sessao KDE. Nao reinicia KWin no Wayland.
set -Eeuo pipefail

mode="${1:---apply}"
# Seleciona a implementação aplicável ao valor de "$mode"; os demais casos seguem os seus próprios
# caminhos.
case "$mode" in
  --apply|--status) ;;
  *) printf 'Uso: bash scripts/efeito-lampada-magica.sh [--apply|--status]\n' >&2; exit 2 ;;
esac

if [[ "$EUID" -eq 0 ]]; then
  printf 'ERRO: execute como usuario normal, sem sudo.\n' >&2
  exit 1
fi
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
command -v kreadconfig6 >/dev/null 2>&1 || {
  printf 'ERRO: kreadconfig6 nao encontrado.\n' >&2
  exit 1
}
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
config="${XDG_CONFIG_HOME:-$HOME/.config}/kwinrc"
current="$(kreadconfig6 --file kwinrc --group Plugins --key magiclampEnabled 2>/dev/null || true)"
if [[ "$mode" == --status ]]; then
  printf 'Magic Lamp em kwinrc: %s\n' "${current:-nao definido}"
  printf 'Minimizacao alternativa (squash): %s\n' "$(kreadconfig6 --file kwinrc --group Plugins --key squashEnabled 2>/dev/null || true)"
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v qdbus6 >/dev/null 2>&1; then
    printf 'KWin Effects (D-Bus):\n'
    # Envia a operação ao componente da sessão gráfica por D-Bus.
    qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.listOfEffects 2>/dev/null || true
  fi
  exit 0
fi

# Seleciona a implementação aplicável ao valor de "${XDG_CURRENT_DESKTOP:-}"; os demais casos seguem
# os seus próprios caminhos.
case "${XDG_CURRENT_DESKTOP:-}" in
  *KDE*|*Plasma*) ;;
  *) printf 'ERRO: entre na sessao KDE Plasma antes de aplicar.\n' >&2; exit 1 ;;
esac
[[ "${XDG_SESSION_TYPE:-}" == wayland || "${XDG_SESSION_TYPE:-}" == x11 ]] || {
  printf 'ERRO: sessao grafica KDE nao identificada.\n' >&2
  exit 1
}
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
command -v kwriteconfig6 >/dev/null 2>&1 || {
  printf 'ERRO: kwriteconfig6 nao encontrado.\n' >&2
  exit 1
}
# Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
if [[ -L "$config" ]]; then
  printf 'ERRO: kwinrc e um link simbolico; configuracao nao modificada.\n' >&2
  exit 1
fi
# Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
mkdir -p -- "${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/backups"
# Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
if [[ -f "$config" ]]; then
  # Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
  backup="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/backups/kwinrc-pre-magiclamp-$(date +%Y%m%d-%H%M%S)-$$"
  # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
  cp -p -- "$config" "$backup"
  printf 'Backup anterior: %s\n' "$backup"
fi

# Efeito nativo; squash compete pela mesma transicao de minimizar.
kwriteconfig6 --file kwinrc --group Plugins --key magiclampEnabled --type bool true
# Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
kwriteconfig6 --file kwinrc --group Plugins --key squashEnabled --type bool false

# Reconfigure KWin e tente carregar o efeito em tempo real.
# Apenas gravar kwinrc nao garante carregamento ate o proximo login.
if command -v qdbus6 >/dev/null 2>&1; then
  # Envia a operação ao componente da sessão gráfica por D-Bus.
  qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 ||
    printf 'AVISO: nao foi possivel solicitar reconfigure ao KWin.\n' >&2
  if qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.loadEffect magiclamp >/dev/null 2>&1; then
    printf 'Magic Lamp: solicitacao de carregamento enviada ao KWin.\n'
  else
    printf 'AVISO: KWin nao confirmou loadEffect magiclamp; confira suporte do efeito e entre novamente na sessao.\n' >&2
  fi
else
  printf 'AVISO: qdbus6 ausente; configuracao salva para o proximo login.\n' >&2
fi
printf 'Magic Lamp configurada; teste minimizando uma janela.\n'
