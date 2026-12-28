#!/usr/bin/env bash
# Configura atalhos do Plasma e lançadores auxiliares com backup das configurações gerenciadas.
# Mapeamento Windows -> Plasma 6. Backup e sem alterar atalhos padrao do usuario sem necessidade.
set -Eeuo pipefail
MODE="${1:---dry-run}"
# Seleciona a implementação aplicável ao valor de "$MODE"; os demais casos seguem os seus próprios
# caminhos.
case "$MODE" in --apply|--dry-run) ;; *) echo "Uso: $0 --dry-run|--apply" >&2; exit 2 ;; esac
[[ "$EUID" -ne 0 ]] || { echo "Execute como usuario comum." >&2; exit 1; }
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
APPLICATIONS="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
SHORTCUTS="$CONFIG/kglobalshortcutsrc"
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
BACKUPS="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/shortcuts"
# Nunca substituir combinações desconhecidas. Os atalhos nativos abaixo
# sao escritos apenas se a acao existir e nao tiver outra atribuicao.
native=(
  'kwin|Show Desktop|Meta+D'
  'kwin|Overview|Meta+Tab'
  'kwin|Window Quick Tile Left|Meta+Left'
  'kwin|Window Quick Tile Right|Meta+Right'
  'kwin|Window Maximize|Meta+Up'
  'kwin|Window Minimize|Meta+Down'
  'kwin|Switch One Desktop to the Left|Meta+Ctrl+Left'
  'kwin|Switch One Desktop to the Right|Meta+Ctrl+Right'
  'kwin|Walk Through Windows|Alt+Tab'
  'kwin|Window Close|Alt+F4'
  'ksmserver|Lock Session|Meta+L'
  'plasmashell|show-on-mouse-pos|Meta+V'
)
apps=(
  'dolphin|dolphin|Meta+E'
  'settings|systemsettings|Meta+I'
  'terminal|konsole|Ctrl+Alt+T'
  'monitor|plasma-systemmonitor|Ctrl+Shift+Esc'
  'runner|krunner|Meta+R'
  'screenshot|spectacle -r|Meta+Shift+S'
  'code|code|Ctrl+Alt+C'
)
if [[ "$MODE" == --dry-run ]]; then
  printf 'Atalhos Windows para KDE Plasma 6 (sem alteracoes):\n'
  printf '  %s\n' "${native[@]}" "${apps[@]}"
  exit 0
fi
[[ -f "$SHORTCUTS" && ! -L "$SHORTCUTS" ]] || { echo "Arquivo de atalhos KDE ausente ou link simbolico; abortando." >&2; exit 1; }
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
command -v kwriteconfig6 >/dev/null || { echo "kwriteconfig6 indisponivel." >&2; exit 1; }
# Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
mkdir -p -m 700 "$BACKUPS" "$APPLICATIONS"
# Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
cp -p "$SHORTCUTS" "$BACKUPS/kglobalshortcutsrc-$(date +%Y%m%d-%H%M%S)-$$.bak"
# Percorre os itens disponíveis, usando entry como o elemento corrente de cada iteração.
for entry in "${native[@]}"; do
  # Lê o valor/registro sem interpretar escapes de barra invertida.
  IFS='|' read -r group action desired <<< "$entry"
  current="$(kreadconfig6 --file kglobalshortcutsrc --group "$group" --key "$action" 2>/dev/null || true)"
  [[ -n "$current" ]] || { echo "Nao encontrado: $group/$action"; continue; }
  # Preservar configuracoes personalizadas, se ja estiverem atribuidas.
  current_shortcut="${current%%,*}"
  default_shortcut="${current#*,}"; default_shortcut="${default_shortcut%%,*}"
  # Permite migrar o atalho original, nao um atalho personalizado.
  if [[ "$current_shortcut" == "$default_shortcut" ]]; then current_shortcut=none; fi
  # Meta+W e o padrao KDE para Visao Geral. O preset Windows o move para Meta+Tab.
  if [[ "$group" == kwin && "$action" == Overview && "$current_shortcut" == "Meta+W" ]]; then
    current_shortcut=none
  fi
  if [[ "$current_shortcut" != 'none' && -n "$current_shortcut" && "$current_shortcut" != "$desired" ]]; then
    echo "Preservado (atalho personalizado): $group/$action -> $current_shortcut"
    continue
  fi
  if [[ "$current_shortcut" != "$desired" ]]; then
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kglobalshortcutsrc --group "$group" --key "$action" "$desired,${current#*,}"
  fi
done
# Percorre os itens disponíveis, usando entry como o elemento corrente de cada iteração.
for entry in "${apps[@]}"; do
  # Lê o valor/registro sem interpretar escapes de barra invertida.
  IFS='|' read -r name command shortcut <<< "$entry"
  binary="${command%% *}"
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if ! command -v "$binary" >/dev/null 2>&1; then
    echo "Ignorado (aplicativo ausente): $binary"
    continue
  fi
  target="$APPLICATIONS/linux-hybrid-$name.desktop"
  # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
  if [[ -e "$target" && ! -f "$target" || -L "$target" ]]; then
    echo "Nao alterando caminho inseguro: $target" >&2
    continue
  fi
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$target" ]] && ! grep -q '^X-Linux-Hybrid-Managed=true$' "$target"; then
    echo "Nao sobrescrever atalho nao gerenciado: $target"
    continue
  fi
  cat > "$target" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Linux Hybrid - $name
Exec=$command
NoDisplay=true
Terminal=false
X-Linux-Hybrid-Managed=true
X-KDE-GlobalAccel-CommandShortcut=true
X-KDE-Shortcuts=$shortcut
DESKTOP
  # Registrar a configuracao de atalho no arquivo de preferencias do KDE.
  # O daemon pode exigir logout/login para importar o novo aplicativo.
  kwriteconfig6 --file kglobalshortcutsrc --group "linux-hybrid-$name.desktop" \
    --key _launch "$shortcut,none,Linux Hybrid - $name"
done
# Confere se a dependência/componente já existe antes de escolher a próxima ação.
if command -v kbuildsycoca6 >/dev/null 2>&1; then kbuildsycoca6 --noincremental >/dev/null 2>&1 || true; fi
echo "Atalhos gravados no KDE (backup: $BACKUPS). Confira Configuracoes > Atalhos."
echo "No Plasma 6 Wayland, o registro em tempo real de lancadores nao e garantido; faca logout/login e teste."