#!/usr/bin/env bash
# Gerencia presets Cinnamon, configura Plank, guarda snapshots originais e restaura backups visuais
# sem reinstalar pacotes.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$ROOT/lib/platform.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$ROOT/lib/core.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$ROOT/lib/cinnamon-themes.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$ROOT/lib/cinnamon-panel.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$ROOT/lib/cinnamon-wallpaper.sh"
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/cinnamon"
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
auto="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/linux-hybrid-plank.desktop"
dock_schema="net.launchpad.plank.dock.settings:/net/launchpad/plank/docks/dock1/"
profiles=(cinnamon-macos cinnamon-sweet cinnamon-catppuccin cinnamon-minimalist cinnamon-windows11 cinnamon-classic)
# Descreve a interface de linha de comando.
usage() {
  printf '%s\n' 'Uso: bash scripts/perfis-cinnamon.sh aplicar NOME [--dry-run]' \
    '     bash scripts/perfis-cinnamon.sh listar|atual|restaurar|restaurar-original' \
    '     bash scripts/perfis-cinnamon.sh dock on|off|repair' \
    '     bash scripts/perfis-cinnamon.sh status'
  printf 'Perfis: %s\n' "${profiles[*]}"
}
# Retorna sucesso somente se o nome solicitado pertence aos presets aceitos.
valid() { local p; for p in "${profiles[@]}"; do [[ "$1" != "$p" ]] || return 0; done; return 1; }
dry=0
args=()
# Percorre os itens disponíveis, usando arg como o elemento corrente de cada iteração.
for arg in "$@"; do
  # Seleciona a implementação aplicável ao valor de "$arg"; os demais casos seguem os seus próprios
  # caminhos.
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
# Valida usuário comum, sessão gráfica e dependências sem modificar a configuração.
session() {
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$EUID" != 0 ]] || die "Execute como usuario normal."
  cinnamon_session_ok || die "Entre em Cinnamon (X11, nao Wayland) e abra um terminal da sessao para usar Plank."
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  require_cmd dconf; require_cmd gsettings; require_cmd python3
  gsettings list-keys org.cinnamon >/dev/null || die "Schema Cinnamon indisponivel."
}
# Salva os dumps Cinnamon/Plank, o autostart gerenciado e o perfil corrente; mantém o marcador
# original.
backup() {
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p -m 700 "$state"
  local b
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  b="$(mktemp -d "$state/backup.XXXXXXXX")"
  # Exporta somente o namespace dconf indicado para preservar suas chaves.
  dconf dump /org/cinnamon/ > "$b/cinnamon"
  # Exporta somente o namespace dconf indicado para preservar suas chaves.
  dconf dump /net/launchpad/plank/ > "$b/plank"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$auto" ]]; then cp -- "$auto" "$b/autostart"; fi
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$state/current" ]]; then cp -- "$state/current" "$b/current"; fi
  printf '%s\n' "$b" > "$state/last-backup"
  [[ -f "$state/original" ]] || printf '%s\n' "$b" > "$state/original"
}
# Verifica se o snapshot está na pasta esperada, contém os dumps e não usa links simbólicos.
valid_backup() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local b="$1"
  [[ "${b%/*}" == "$state" && "${b##*/}" =~ ^backup\.[a-zA-Z0-9]+$ && -d "$b" && ! -L "$b" && -f "$b/cinnamon" && ! -L "$b/cinnamon" && -f "$b/plank" && ! -L "$b/plank" && ! -L "$b/autostart" && ! -L "$b/current" ]]
}
# Valida o snapshot e recupera dconf, Plank, autostart e marcador; retorna falha para o chamador
# recuperar o backup de segurança.
restore() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local b="$1"
  valid_backup "$b" || return 1
  # Limpa somente o namespace registrado para que o backup possa ser carregado sem valores
  # residuais.
  dconf reset -f /org/cinnamon/ || return 1
  # Carrega os valores do dump salvo; arquivo vazio representa ausência de preferências explícitas.
  [[ ! -s "$b/cinnamon" ]] || dconf load /org/cinnamon/ < "$b/cinnamon" || return 1
  # Limpa somente o namespace registrado para que o backup possa ser carregado sem valores
  # residuais.
  dconf reset -f /net/launchpad/plank/ || return 1
  # Carrega os valores do dump salvo; arquivo vazio representa ausência de preferências explícitas.
  [[ ! -s "$b/plank" ]] || dconf load /net/launchpad/plank/ < "$b/plank" || return 1
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$b/autostart" ]]; then
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p "$(dirname "$auto")" && cp -- "$b/autostart" "$auto" || return 1
  else rm -f -- "$auto" || return 1; fi
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$b/current" ]]; then cp -- "$b/current" "$state/current" || return 1
  else rm -f -- "$state/current" || return 1; fi
  info "Backup restaurado. Saia e entre na sessao para atualizar a dock."
}
# Delega a sincronização dos botões Cinnamon/GTK ao script específico.
repair_window_buttons() {
  bash "$ROOT/scripts/botoes-cinnamon.sh" --apply || warn "Botoes Cinnamon/GTK: execute scripts/botoes-cinnamon.sh --verify."
}
# Valida requisitos da dock antes de criar ou mover componentes do painel.
dock_preflight() {
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  require_cmd plank
  local key
  # Percorre os itens disponíveis, usando key como o elemento corrente de cada iteração.
  for key in position alignment icon-size hide-mode zoom-percent zoom-enabled theme; do
    gsettings range "$dock_schema" "$key" >/dev/null || die "Configuracao Plank indisponivel: $key. Instale Plank pelo perfil premium."
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$(gsettings writable "$dock_schema" "$key")" == true ]] || die "Configuracao Plank bloqueada: $key"
  done
}
# Configura Plank e os recursos da dock conforme o preset escolhido.
dock_on() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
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
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  require_cmd plank
  # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
  gsettings set "$dock_schema" position bottom
  # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
  gsettings set "$dock_schema" alignment center
  # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
  gsettings set "$dock_schema" icon-size "$size"
  hide_range="$(gsettings range "$dock_schema" hide-mode)"
  hide_mode="${CINNAMON_PLANK_HIDE_MODE:-}"
  if [[ "$style" == cinnamon-catppuccin && -z "$hide_mode" ]]; then
    hide_mode="${CINNAMON_CATPPUCCIN_HIDE_MODE:-}"
  fi
  if [[ -z "$hide_mode" ]]; then
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
    if command -v systemd-detect-virt >/dev/null && systemd-detect-virt --vm --quiet; then
      hide_mode=none
    elif [[ "$style" == cinnamon-catppuccin ]]; then
      hide_mode=auto
    else
      hide_mode=intelligent
    fi
  fi
  # Seleciona a implementação aplicável ao valor de "$hide_mode"; os demais casos seguem os seus
  # próprios caminhos.
  case "$hide_mode" in
    none|intelligent) ;;
    auto)
      if ! grep -Fxq "'auto'" <<< "$hide_range"; then hide_mode=autohide; fi ;;
    *) die "CINNAMON_PLANK_HIDE_MODE deve ser none, intelligent ou auto." ;;
  esac
  grep -Fxq "'$hide_mode'" <<< "$hide_range" || die "Modo Plank indisponivel: $hide_mode."
  # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
  gsettings set "$dock_schema" hide-mode "$hide_mode"
  if [[ "$style" == cinnamon-catppuccin && "$hide_mode" == none ]]; then dock_overlay=1; fi
  info "Visibilidade Plank: $hide_mode"
  if gsettings range "$dock_schema" pressure-reveal >/dev/null 2>&1; then gsettings set "$dock_schema" pressure-reveal false; fi
  if gsettings range "$dock_schema" hide-delay >/dev/null 2>&1; then gsettings set "$dock_schema" hide-delay 700; fi
  if gsettings range "$dock_schema" unhide-delay >/dev/null 2>&1; then gsettings set "$dock_schema" unhide-delay 0; fi
  # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
  gsettings set "$dock_schema" zoom-percent 150
  # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
  gsettings set "$dock_schema" zoom-enabled true
  if [[ "$style" == cinnamon-catppuccin ]]; then
    # Content-addressed theme: repair old installed copies without overwriting
    # the user's edited theme or invalidating saved dconf backups.
    theme_name="Linux-Hybrid-Catppuccin-$(sha256sum "$ROOT/assets/plank-catppuccin/dock.theme" | cut -c1-12)"
    # Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
    theme_dir="${XDG_DATA_HOME:-$HOME/.local/share}/plank/themes/$theme_name"
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ ! -L "$theme_dir" ]] || die "Diretorio do tema e um symlink."
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p "$theme_dir"
    # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
    if [[ ! -e "$theme_dir/dock.theme" && ! -L "$theme_dir/dock.theme" ]]; then
      # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
      cp -- "$ROOT/assets/plank-catppuccin/dock.theme" "$theme_dir/dock.theme"
    fi
    # Plank serializes dock.theme with comments on startup. Compare the
    # managed values, not bytes, so repeated application remains idempotent.
    [[ -f "$theme_dir/dock.theme" && ! -L "$theme_dir/dock.theme" ]] || die "Tema gerenciado invalido: $theme_dir"
    # Executa o bloco Python incorporado; seus argumentos são passados pelo Bash, não interpolados
    # como código.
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
    # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
    gsettings set "$dock_schema" theme "$theme_name"
    if gsettings range "$dock_schema" offset >/dev/null 2>&1; then gsettings set "$dock_schema" offset 0; fi
    if gsettings range "$dock_schema" items-alignment >/dev/null 2>&1; then gsettings set "$dock_schema" items-alignment center; fi
  elif [[ "$(gsettings get "$dock_schema" theme)" == "'Linux-Hybrid-Catppuccin"* ]]; then
    gsettings reset "$dock_schema" theme
  fi
  dock_write_autostart
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$(gsettings get "$dock_schema" zoom-enabled)" == true ]] || die "Plank nao confirmou zoom-enabled; confira o pacote instalado."
}
# The selected dock is a desktop component, not an optional background app.
# Copy the login launcher into persistent per-user state (not the checkout).
# Gera Exec da entrada Desktop, escapando caracteres especiais do caminho do launcher persistente.
dock_autostart_exec() {
  # Executa o bloco Python incorporado; seus argumentos são passados pelo Bash, não interpolados
  # como código.
  python3 - "$state/plank-overlay-x11.sh" <<'PY_EXEC'
import sys
path = sys.argv[1]
if '\n' in path or '\r' in path:
    raise SystemExit("Invalid autostart path")
arg = ''.join(('\\' + c) if c in (chr(92), chr(34), chr(36), chr(96)) else c for c in path)
print('bash "' + arg.replace('\\', '\\\\').replace('%', '%%') + '" --start')
PY_EXEC
}
# Copia o launcher para o estado do usuário e grava a entrada XDG Cinnamon X11 de forma atômica.
dock_write_autostart() {
  local startup tmp
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ ! -L "$auto" && ( ! -e "$auto" || -f "$auto" ) ]] || die "Entrada de autostart especial; preservada: $auto"
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p "$state" "$(dirname "$auto")"
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ ! -L "$state/plank-overlay-x11.sh" && ( ! -e "$state/plank-overlay-x11.sh" || -f "$state/plank-overlay-x11.sh" ) ]] || die "Launcher especial; preservado."
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  install -m 700 "$ROOT/scripts/plank-overlay-x11.sh" "$state/plank-overlay-x11.sh"
  startup="$(dock_autostart_exec)" || die "Nao foi possivel gerar o launcher de login."
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  tmp="$(mktemp "$(dirname "$auto")/.plank-autostart.XXXXXXXX")" || die "Falha ao criar arquivo temporario."
  if ! printf '[Desktop Entry]\nType=Application\nName=Linux Hybrid Plank\nExec=%s\nTryExec=plank\nOnlyShowIn=X-Cinnamon;Cinnamon;\nHidden=false\nX-GNOME-Autostart-enabled=true\n' "$startup" > "$tmp" ||
     ! mv -f -- "$tmp" "$auto"; then
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -f -- "$tmp"
    die "Falha ao gravar autostart Plank."
  fi
}
# Confere launcher executável e os campos exatos da entrada XDG para detectar configurações antigas.
dock_autostart_enabled() {
  local startup
  startup="$(dock_autostart_exec)" || return 1
  [[ -f "$auto" && ! -L "$auto" && -x "$state/plank-overlay-x11.sh" ]] &&
    grep -Fxq 'Hidden=false' "$auto" &&
    grep -Fxq 'X-GNOME-Autostart-enabled=true' "$auto" &&
    grep -Fxq 'OnlyShowIn=X-Cinnamon;Cinnamon;' "$auto" &&
    grep -Fxq 'TryExec=plank' "$auto" &&
    grep -Fxq "Exec=$startup" "$auto"
}
# Repair an existing managed entry without touching dconf, panel, theme,
# wallpaper, launchers or Magic Lamp. An explicitly disabled dock (off) is
# not resurrected unless the user selects dock on.
# Repara apenas a entrada XDG e o launcher do Plank; preserva a escolha dock off e o visual
# existente.
dock_repair() {
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -f "$auto" && ! -L "$auto" ]] || die "Entrada gerenciada ausente; se deseja ativar a dock, use dock on."
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  require_cmd plank
  backup
  dock_write_autostart
  dock_autostart_enabled || die "Autostart Plank nao confirmado."
  if ! pgrep -u "$UID" -x plank >/dev/null; then
    dock_overlay=0
    if [[ "$(gsettings get "$dock_schema" hide-mode 2>/dev/null || true)" == "'none'" &&
          "$(gsettings get "$dock_schema" theme 2>/dev/null || true)" == "'Linux-Hybrid-Catppuccin"* ]]; then
      dock_overlay=1
    fi
    dock_restart
  fi
  info "Dock configurada para iniciar a cada login Cinnamon X11. Tema e painel preservados."
}
# Restart after Cinnamon panel and GTK theme changes, not while they are in flight.
# Recarrega Plank depois de mudar painel/tema para refletir a sessão.
dock_restart() {
  local i plank_log="$state/plank.log"
  if pgrep -u "$UID" -x plank >/dev/null; then
    pkill -u "$UID" -x plank || true
    # Percorre os itens disponíveis, usando i como o elemento corrente de cada iteração.
    for i in {1..20}; do
      pgrep -u "$UID" -x plank >/dev/null || break
      sleep 0.15
    done
    if pgrep -u "$UID" -x plank >/dev/null; then
      die "Plank nao encerrou; confira outras entradas de autostart."
    fi
  fi
  nohup plank > "$plank_log" 2>&1 </dev/null &
  # Percorre os itens disponíveis, usando i como o elemento corrente de cada iteração.
  for i in {1..20}; do
    sleep 0.15
    if pgrep -u "$UID" -x plank >/dev/null; then
      sleep 0.5
      pgrep -u "$UID" -x plank >/dev/null || continue
      if (( ${dock_overlay:-0} )); then
        bash "$state/plank-overlay-x11.sh" --apply || warn "Nao foi possivel liberar a area reservada do Plank. Verifique wmctrl e xprop."
      fi
      info "Plank reiniciado; log: $plank_log"
      return 0
    fi
  done
  die "Plank nao iniciou; consulte $plank_log"
}
# Desliga somente a dock gerenciada pelo script, sem desinstalar pacotes.
dock_off() { rm -f -- "$auto"; pkill -u "$UID" -x plank || true; }
# Ativa a extensão Magic Lamp por meio do instalador dedicado.
magic_lamp_enable() { python3 "$ROOT/scripts/cinnamon-magic-lamp.py" enable; }
# Consulta tema, dock, painel, zoom e efeito Magic Lamp, registrando divergências.
visual_status() {
  local missing=0 key value
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v plank >/dev/null && pgrep -u "$UID" -x plank >/dev/null; then
    info "Plank em execucao: $(plank --version 2>/dev/null || printf 'versao desconhecida')"
  else
    warn "Plank nao esta em execucao."; missing=1
  fi
  # Percorre os itens disponíveis, usando key como o elemento corrente de cada iteração.
  for key in position alignment hide-mode zoom-percent zoom-enabled; do
    if value="$(gsettings get "$dock_schema" "$key")"; then info "$key=$value"; else missing=1; fi
  done
  if [[ "$(gsettings get "$dock_schema" zoom-enabled 2>/dev/null || true)" != true ]]; then
    warn "Zoom Plank desativado ou indisponivel."; missing=1
  fi
  if dock_autostart_enabled; then info "Autostart Plank habilitado para o login Cinnamon X11."
  else warn "Autostart Plank ausente, desativado ou antigo; use dock repair (ou dock on se desativou a dock)."; missing=1; fi
  info "Se o zoom estiver configurado mas nao animar, confira suporte ao zoom na compilacao do Plank. Plank Reloaded e uma alternativa X11."
  python3 "$ROOT/scripts/cinnamon-magic-lamp.py" status || missing=1
  info "Logs Plank: $state/plank.log e $state/plank-login.log"
  (( missing == 0 ))
}
# Seleciona a implementação aplicável ao valor de "$cmd"; os demais casos seguem os seus próprios
# caminhos.
case "$cmd" in
  listar) (( ${#args[@]} <= 1 )) || { usage; die "Argumentos extras em listar."; }; printf '%s\n' "${profiles[@]}"; exit 0;;
  atual) (( ${#args[@]} == 1 )) || { usage; die "Argumentos extras em atual."; }; if [[ -f "$state/current" ]]; then cat "$state/current"; else echo "Sem perfil registrado"; fi; exit 0;;
  aplicar) if (( ${#args[@]} != 2 )) || ! valid "$name"; then usage; die "Perfil invalido ou argumentos extras: ${name:-<ausente>}. Copie somente um comando."; fi;;
  dock) (( ${#args[@]} == 2 )) && [[ "$name" == on || "$name" == off || "$name" == repair ]] || die "Use dock on|off|repair.";;
  restaurar|restaurar-original|status) (( ${#args[@]} == 1 )) || die "Argumentos extras em $cmd.";;
  *) die "Use listar|atual|aplicar NOME|dock on|off|repair|status|restaurar|restaurar-original [--dry-run]";;
esac
if (( dry )); then
  info "SIMULACAO Cinnamon: $cmd $name; sem alteracoes"
  if [[ "$cmd" == aplicar && ( "$name" == cinnamon-sweet || "$name" == cinnamon-catppuccin ) ]]; then
    info "Tema: $(cinnamon_theme_name "$name"); instala se ausente, sem sudo."
    [[ "$name" != cinnamon-catppuccin ]] || info "Catppuccin: dock central 36-48px, tema Mocha translucido, painel superior 28px sempre visivel."
  fi
  if [[ "$cmd" == aplicar ]]; then info "Wallpaper: $name (classic restaura snapshot original); sem alteracoes."; fi
  # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
  # ocorreu.
  if [[ "$cmd" == dock && "$name" == on || "$cmd" == aplicar && "$name" =~ ^cinnamon-(macos|sweet|catppuccin)$ ]]; then info "Magic Lamp: Cinnamon Spices, instalacao e ativacao sem sudo; Plank: inicio nesta sessao e automatico nos proximos logins Cinnamon X11."; fi
  if [[ "$cmd" == dock && "$name" == repair ]]; then info "Reparar somente o autostart Plank (sem reaplicar visual) e iniciar se ausente."; fi
  exit 0
fi
session
# Seleciona a implementação aplicável ao valor de "$cmd"; os demais casos seguem os seus próprios
# caminhos.
case "$cmd" in
  status) visual_status;;
  restaurar|restaurar-original)
    marker=last-backup
    [[ "$cmd" != restaurar-original ]] || marker=original
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ -f "$state/$marker" ]] || die "Sem backup Cinnamon ($marker); nenhuma alteracao."
    selected="$(cat "$state/$marker")"
    valid_backup "$selected" || die "Backup Cinnamon invalido; nenhuma alteracao."
    backup
    recovery="$(cat "$state/last-backup")"
    if ! restore "$selected"; then
      restore "$recovery" || warn "Reversao parcial; backup: $recovery"
      die "Falha ao restaurar $selected; backup de seguranca: $recovery"
    fi
    ;;
  dock) if [[ "$name" == repair ]]; then dock_repair; exit $?; fi
    if [[ "$name" == on ]]; then dock_preflight; fi; backup
    if [[ "$name" == on ]]; then
      style="$(cat "$state/current" 2>/dev/null || true)"
      compact=0; [[ "$style" != cinnamon-catppuccin ]] || compact=1
      dock_on "$style"; cinnamon_panel_for_dock on "$compact"
      dock_restart
      magic_lamp_enable || die "Dock configurada, mas Magic Lamp falhou; veja o diagnostico acima."
    else cinnamon_panel_for_dock off; dock_off; fi;;
  aplicar)
    if [[ "$name" == cinnamon-classic ]]; then
      # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
      if [[ ! -f "$state/original" ]]; then backup; repair_window_buttons; printf '%s\n' "$name" > "$state/current"; info "Visual atual salvo como original."; exit 0; fi
      # O visual classic restaura todo /org/cinnamon/, inclusive gestos.
      # Preservar a configuracao de gestos da sessao; restaurar explicitamente
      # um backup (comando restaurar) continua recuperando o snapshot inteiro.
      gestures_before="$(dconf dump /org/cinnamon/gestures/)"
      backup; restore "$(cat "$state/original")" || die "Falha ao restaurar snapshot original."
      # Limpa somente o namespace registrado para que o backup possa ser carregado sem valores
      # residuais.
      dconf reset -f /org/cinnamon/gestures/
      if [[ -n "$gestures_before" ]]; then
        printf '%s\n' "$gestures_before" | dconf load /org/cinnamon/gestures/
      fi
      repair_window_buttons
      printf '%s\n' "$name" > "$state/current"
      bash "$ROOT/scripts/atalhos-windows-cinnamon.sh" --apply || warn "Confira os atalhos."
      exit 0
    fi
    theme=""
    if [[ "$name" == cinnamon-windows11 ]]; then cinnamon_theme_path Mint-Y-Dark-Blue >/dev/null || die "Tema nativo Mint-Y-Dark-Blue ausente."; fi
    if [[ "$name" != cinnamon-minimalist && "$name" != cinnamon-windows11 ]]; then dock_preflight; fi
    # Seleciona a implementação aplicável ao valor de "$name"; os demais casos seguem os seus
    # próprios caminhos.
    case "$name" in
      cinnamon-sweet|cinnamon-catppuccin)
        theme="$(cinnamon_theme_name "$name")"
        cinnamon_theme_fetch "$name" "$theme"
        ;;
    esac
    wallpaper="$(cinnamon_wallpaper_resolve "$name" "${XDG_DATA_HOME:-$HOME/.local/share}")" || die "Wallpaper ausente ou invalido para $name; perfil atual preservado."
    backup
    if [[ "$name" == cinnamon-windows11 ]]; then
      cinnamon_windows11_panel || die "Layout Windows 11 nao aplicado; confira o painel ou restaure o backup."
      dock_off
      cinnamon_theme_apply Mint-Y-Dark-Blue
      # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
      gsettings set org.cinnamon.desktop.interface icon-theme Mint-Y-Blue
      # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
      gsettings set org.cinnamon desktop-effects true
    elif [[ "$name" == cinnamon-minimalist ]]; then
      cinnamon_panel_for_dock off; dock_off; python3 "$ROOT/scripts/cinnamon-magic-lamp.py" disable; gsettings set org.cinnamon desktop-effects false
    else
      # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
      gsettings set org.cinnamon desktop-effects true
      compact=0; [[ "$name" != cinnamon-catppuccin ]] || compact=1
      dock_on "$name"
      cinnamon_panel_for_dock on "$compact"
      [[ -z "$theme" ]] || cinnamon_theme_apply "$theme"
      if [[ "$name" == cinnamon-catppuccin ]]; then
        cinnamon_catppuccin_details
      fi
      dock_restart
    fi
    cinnamon_wallpaper_apply "$wallpaper" || die "Falha ao aplicar wallpaper de $name. Use restaurar para recuperar o backup."
    repair_window_buttons
    printf '%s\n' "$name" > "$state/current"
    bash "$ROOT/scripts/atalhos-windows-cinnamon.sh" --apply || warn "Confira os atalhos nas configuracoes do Cinnamon."
    if [[ "$name" =~ ^cinnamon-(macos|sweet|catppuccin)$ ]]; then
      magic_lamp_enable || die "Visual aplicado, mas Magic Lamp falhou; execute dock on para reparar."
    fi
    ;;
esac

