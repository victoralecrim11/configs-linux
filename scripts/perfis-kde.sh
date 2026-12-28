#!/usr/bin/env bash
# Gerencia snapshots KDE, catálogo, recursos, histórico, lixeira, dock e recuperação de
# configurações do Plasma.
# Linux Hybrid KDE Appearance Profiles v2.1
# Salva e aplica perfis nomeados de aparencia. Nao instala pacotes.
set -Eeuo pipefail
# Restringe as permissões padrão de arquivos de estado criados pelo processo.
umask 077
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/kde-wallpaper.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$(dirname -- "${BASH_SOURCE[0]}")/../lib/kde-dark.sh"

# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
ROOT="$DATA_DIR/linux-hybrid/profiles"
HISTORY="$ROOT/.historico"
TRASH="$ROOT/.lixeira"
ACTIVE="$ROOT/.ativo"
LEGACY="$DATA_DIR/kubuntu-hybrid/perfis-alternancia"
PLASMA="plasma-org.kde.plasma.desktop-appletsrc"
AUTOSTART="autostart/com.bhyoo.krema.autostart.desktop"
FILES=("$PLASMA" plasmashellrc plasmarc kdeglobals kwinrc ksplashrc kscreenlockerrc kcmfonts kremarc "$AUTOSTART")
RESOURCES=(plasma/look-and-feel plasma/desktoptheme color-schemes aurorae/themes icons wallpapers fonts)

# Relata erro no stderr e encerra com código diferente de zero.
die() { printf 'ERRO: %s\n' "$*" >&2; exit 1; }
# Emite mensagem de andamento do gerenciador.
msg() { printf '%s\n' "$*"; }
# Descreve a interface de linha de comando.
usage() {
cat <<'HELP'
Gerenciador de perfis visuais KDE Plasma 6 (nao instala aplicativos)
Uso:
  bash scripts/perfis-kde.sh catalogo
  bash scripts/perfis-kde.sh instalar-preset NOME [--dry-run]
  bash scripts/perfis-kde.sh instalar-presets [--dry-run]
  bash scripts/perfis-kde.sh criar NOME [--recursos] [--dock on|off|keep]
  bash scripts/perfis-kde.sh editar NOME [--recursos] [--dock on|off|keep]
  bash scripts/perfis-kde.sh duplicar ORIGEM DESTINO
  bash scripts/perfis-kde.sh renomear ANTIGO NOVO
  bash scripts/perfis-kde.sh excluir NOME [--yes]
  bash scripts/perfis-kde.sh lixeira
  bash scripts/perfis-kde.sh restaurar-excluido NOME
  bash scripts/perfis-kde.sh historico NOME
  bash scripts/perfis-kde.sh restaurar-versao NOME ID_VERSAO
  bash scripts/perfis-kde.sh comparar NOME
  bash scripts/perfis-kde.sh listar|atual|status|detalhes NOME
  bash scripts/perfis-kde.sh aplicar NOME [--dock on|off|keep] [--dry-run]
  bash scripts/perfis-kde.sh dock on|off
  bash scripts/perfis-kde.sh restaurar-ultimo
  bash scripts/perfis-kde.sh importar-legado original|personalizada

Aliases antigos: salvar=criar; atualizar=editar.
Editar significa capturar o visual KDE atual, NAO editar texto no terminal.
Excluir move o snapshot para uma lixeira local, sem mexer no visual ativo.
Nomes: letras minusculas, numeros, _ e -; ate 40 caracteres.
Use --recursos para copiar temas, icones e wallpapers locais (pode ocupar espaco).
O script nao instala programas nem fontes de terceiros; snapshots sao privados.
HELP
}
# Valida nomes para impedir separadores de caminho e entradas arbitrárias.
valid_name() { [[ "$1" =~ ^[a-z0-9][a-z0-9_-]{0,39}$ ]]; }
# Interrompe quando o nome de perfil não atende às regras do gerenciador.
check_name() { valid_name "$1" || die "Nome invalido: $1 (use a-z, 0-9, _ e -)."; }
# Exige execução pelo usuário comum dono da sessão.
check_user() { [[ "$EUID" -ne 0 ]] || die "Execute como usuario normal, sem sudo."; }
# Valida Plasma/Wayland e comandos necessários antes de operar.
check_kde() {
  [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* || "${XDG_CURRENT_DESKTOP:-}" == *Plasma* ]] ||
    die "Entre numa sessao KDE Plasma antes de salvar/aplicar."
}
# Prepara os diretórios de perfis, histórico e estado local.
prepare() { mkdir -p -- "$ROOT" "$HISTORY" "$TRASH"; }
# Lê uma chave do arquivo de metadados sem carregar seu conteúdo como código.
read_metadata() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local file="$1" key="$2"
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -f "$file" ]] || return 0
  sed -n "s/^$key=//p" "$file" | head -n 1
}
# Identifica o estado da dock pela configuração e sessão atuais.
dock_detect() {
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$CONFIG_DIR/$AUTOSTART" ]] &&
    grep -q '^Hidden=true$' "$CONFIG_DIR/$AUTOSTART"; then
    echo off
  elif pgrep -x -u "$(id -u)" krema >/dev/null 2>&1; then
    echo on
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  elif command -v krema >/dev/null 2>&1; then
    echo on
  else
    echo keep
  fi
}
# Copia os arquivos gerenciados, metadados e recursos para um snapshot isolado.
capture() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local dir="$1" dock="$2" assets="$3" kind="$4" rel
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p -- "$dir/config"
  printf '%s\n' "${FILES[@]}" > "$dir/tracked.txt"
  # Percorre os itens disponíveis, usando rel como o elemento corrente de cada iteração.
  for rel in "${FILES[@]}"; do
    # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
    if [[ -L "$CONFIG_DIR/$rel" ]]; then
      printf 'ERRO: arquivo KDE e um symlink: %s\n' "$CONFIG_DIR/$rel" >&2
      return 1
    fi
    # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
    if [[ -f "$CONFIG_DIR/$rel" ]]; then
      # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
      mkdir -p -- "$(dirname -- "$dir/config/$rel")"
      # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
      cp -p -- "$CONFIG_DIR/$rel" "$dir/config/$rel" || return 1
    fi
  done
  # O tema global pode definir os icones implicitamente (KConfig defaults),
  # mesmo sem [Icons] Theme em ~/.config/kdeglobals. Registra o tema efetivo
  # DENTRO do snapshot para restauracao fiel em outra instalacao.
  if command -v kreadconfig6 >/dev/null 2>&1 &&
     # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
     # seguinte.
     command -v kwriteconfig6 >/dev/null 2>&1; then
    local effective_icons effective_colors
    effective_icons="$(kreadconfig6 --file kdeglobals --group Icons --key Theme 2>/dev/null || true)"
    effective_colors="$(kreadconfig6 --file kdeglobals --group General --key ColorScheme 2>/dev/null || true)"
    # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
    if [[ -f "$dir/config/kdeglobals" ]]; then
      if [[ -n "$effective_icons" ]]; then
        # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
        kwriteconfig6 --file "$dir/config/kdeglobals" --group Icons --key Theme "$effective_icons" ||
          return 1
      fi
      if [[ -n "$effective_colors" ]]; then
        # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
        kwriteconfig6 --file "$dir/config/kdeglobals" --group General --key ColorScheme "$effective_colors" ||
          return 1
      fi
    fi
  fi
  if [[ "$assets" == 1 ]]; then
    # Percorre os itens disponíveis, usando rel como o elemento corrente de cada iteração.
    for rel in "${RESOURCES[@]}"; do
      # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
      if [[ -d "$DATA_DIR/$rel" && ! -L "$DATA_DIR/$rel" ]]; then
        # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
        mkdir -p -- "$(dirname -- "$dir/resources/$rel")"
        # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de
        # backup/atualização.
        cp -a -- "$DATA_DIR/$rel" "$dir/resources/$rel" || return 1
      fi
    done
  fi
  {
    printf 'format=1\ncreated=%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf 'user_home=%s\ndock=%s\nkind=%s\n' "$HOME" "$dock" "$kind"
    printf 'resources=%s\n' "$assets"
  } > "$dir/info"
  : > "$dir/.snapshot"
}
# Registra a aparência atual e preserva versão anterior quando necessário.
save_profile() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" update="$2" assets="$3" dock="$4" dir tmp old=""
  check_user; check_kde; check_name "$name"
  [[ -s "$CONFIG_DIR/$PLASMA" ]] ||
    die "O Plasma ainda nao criou o painel; entre no KDE e tente novamente."
  prepare
  dir="$ROOT/$name"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -e "$dir" && "$update" == 0 ]]; then
    die "Perfil '$name' ja existe. Use atualizar $name para nova versao com historico."
  fi
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ ! -L "$dir" ]] || die "Perfil nao pode ser um link simbolico."
  if [[ "$dock" == auto ]]; then dock="$(dock_detect)"; fi
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  tmp="$(mktemp -d "$ROOT/.novo-XXXXXXXX")"
  if ! capture "$tmp" "$dock" "$assets" local; then
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -rf -- "$tmp"; die "Falha ao capturar arquivos KDE."
  fi
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -e "$dir" ]]; then
    old="$(unique_archive "$HISTORY" "$name" anterior)"
    # Move ou substitui o recurso no destino definido depois das verificações anteriores.
    mv -- "$dir" "$old" || { rm -rf -- "$tmp"; die "Nao consegui preservar o perfil anterior."; }
  fi
  if ! mv -- "$tmp" "$dir"; then
    [[ -z "$old" ]] || mv -- "$old" "$dir" || true
    die "Nao foi possivel salvar o perfil '$name'."
  fi
  printf '%s\n' "$name" > "$ACTIVE"
  msg "Perfil '$name' salvo em $dir (dock=$dock; recursos=$assets)."
  [[ -z "$old" ]] || msg "Versao anterior preservada em $old"
}
# Resolve o diretório do perfil após validar seu nome.
profile_dir() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1"
  check_name "$name"
  local dir="$ROOT/$name"
  [[ -d "$dir" && ! -L "$dir" && -f "$dir/.snapshot" && -f "$dir/tracked.txt" ]] ||
    die "Perfil '$name' nao existe ou esta incompleto. Execute listar."
  printf '%s\n' "$dir"
}
# IDs de historico incluem o nome e um sufixo exclusivo.
# Escolhe um caminho de histórico que não sobrescreva um arquivo anterior.
unique_archive() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local bucket="$1" name="$2" tag="$3" tmp
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  tmp="$(mktemp -d "$bucket/$name--$tag-$(date +%Y%m%d-%H%M%S)-XXXXXXXX")" ||
    die "Nao foi possivel reservar diretorio para o historico."
  rmdir -- "$tmp" || die "Nao foi possivel preparar destino do historico."
  printf '%s\n' "$tmp"
}
# Confirmacao obrigatoria para excluir snapshot, inclusive em sessao nao interativa.
# Exige confirmação antes de arquivar/remover um perfil salvo.
confirm_delete() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" auto="$2" answer=""
  if [[ "$auto" == 1 ]]; then return 0; fi
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -t 0 ]] || die "Exclusao cancelada: requer terminal para confirmar ou --yes."
  printf "Mover o perfil '%s' para a lixeira local? [s/N] " "$name" >&2
  # Lê o valor/registro sem interpretar escapes de barra invertida.
  read -r answer || die "Operacao cancelada."
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$answer" =~ ^[sSyY]$ ]] || die "Operacao cancelada."
}
# Duplica um snapshot sem aplicar o visual no desktop.
clone_profile() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local source="$1" name="$2" dir temp
  check_user; check_name "$source"; check_name "$name"
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$source" != "$name" ]] || die "Origem e destino devem ser diferentes."
  dir="$(profile_dir "$source")"
  prepare
  [[ ! -e "$ROOT/$name" && ! -L "$ROOT/$name" ]] ||
    die "Perfil de destino '$name' ja existe."
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  temp="$(mktemp -d "$ROOT/.duplicar-XXXXXXXX")"
  if ! cp -a -- "$dir/." "$temp/"; then
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -rf -- "$temp"; die "Nao consegui duplicar o perfil."
  fi
  # Historico e estado ativo permanecem inalterados.
  if ! mv -- "$temp" "$ROOT/$name"; then
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -rf -- "$temp"; die "Nao consegui finalizar a duplicacao."
  fi
  msg "Copia criada: '$source' -> '$name'. Visual atual inalterado."
}
# Renomeia o perfil e ajusta as referências gerenciadas.
rename_profile() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local source="$1" name="$2" from
  check_user; check_name "$source"; check_name "$name"
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$source" != "$name" ]] || die "Origem e destino devem ser diferentes."
  from="$(profile_dir "$source")"
  prepare
  [[ ! -e "$ROOT/$name" && ! -L "$ROOT/$name" ]] ||
    die "Perfil de destino '$name' ja existe."
  # Move ou substitui o recurso no destino definido depois das verificações anteriores.
  mv -- "$from" "$ROOT/$name" || die "Nao foi possivel renomear."
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$ACTIVE" && "$(cat "$ACTIVE")" == "$source" ]]; then
    printf '%s\n' "$name" > "$ACTIVE"
  fi
  msg "Renomeado: '$source' -> '$name'. Visual atual inalterado."
}
# Move o snapshot para a lixeira gerenciada após confirmação.
delete_profile() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" yes="$2" dir moved
  check_user; check_name "$name"
  dir="$(profile_dir "$name")"
  confirm_delete "$name" "$yes"
  prepare
  moved="$(unique_archive "$TRASH" "$name" excluido)"
  # Move ou substitui o recurso no destino definido depois das verificações anteriores.
  mv -- "$dir" "$moved" || die "Nao foi possivel mover para a lixeira."
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$ACTIVE" && "$(cat "$ACTIVE")" == "$name" ]]; then
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -f -- "$ACTIVE"
  fi
  msg "Perfil '$name' movido para a lixeira: $moved"
  msg "Nenhum tema, janela, painel ou aplicativo foi alterado."
}
# Lista os perfis arquivados na lixeira.
show_trash() {
  local folder found=0
  [[ -d "$TRASH" ]] || { msg "Lixeira vazia."; return; }
  # Percorre os itens disponíveis, usando folder como o elemento corrente de cada iteração.
  for folder in "$TRASH"/*; do
    [[ -d "$folder" && ! -L "$folder" && -f "$folder/.snapshot" ]] || continue
    msg "${folder##*/}"
    found=1
  done
  (( found )) || msg "Lixeira vazia."
}
# Recupera um perfil da lixeira sem ativar sua aparência.
restore_deleted() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" folder best="" candidate
  check_user; check_name "$name"
  prepare
  [[ ! -e "$ROOT/$name" && ! -L "$ROOT/$name" ]] ||
    die "Ja existe perfil ativo chamado '$name'. Renomeie-o antes de recuperar."
  # Percorre os itens disponíveis, usando folder como o elemento corrente de cada iteração.
  for folder in "$TRASH/$name"--excluido-*; do
    [[ -d "$folder" && ! -L "$folder" && -f "$folder/.snapshot" ]] || continue
    if [[ -z "$best" || "$folder" -nt "$best" ]]; then best="$folder"; fi
  done
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -n "$best" ]] || die "Nao foi encontrada uma copia excluida de '$name'."
  # Move ou substitui o recurso no destino definido depois das verificações anteriores.
  mv -- "$best" "$ROOT/$name" || die "Falha ao restaurar perfil excluido."
  msg "Perfil '$name' recuperado da lixeira. Para ativa-lo: aplicar $name"
}
# Lista as versões anteriores de um perfil.
show_history() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" folder found=0
  check_name "$name"
  [[ -d "$HISTORY" ]] || { msg "Nenhuma versao arquivada de '$name'."; return; }
  # Percorre os itens disponíveis, usando folder como o elemento corrente de cada iteração.
  for folder in "$HISTORY/$name"--* "$HISTORY/$name"-[0-9]*; do
    [[ -d "$folder" && ! -L "$folder" && -f "$folder/.snapshot" ]] || continue
    msg "${folder##*/}"
    found=1
  done
  (( found )) || msg "Nenhuma versao arquivada de '$name'."
}
# Recupera uma versão específica, mantendo o histórico atual.
restore_version() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" version="$2" old temp current archived
  check_user; check_name "$name"
  # Aceita apenas um identificador de versao devolvido por "historico".
  [[ "$version" =~ ^[a-zA-Z0-9_-]+$ ]] ||
    die "Identificador invalido. Use historico NOME."
  if [[ "$version" != "$name--anterior-"* && ! "$version" =~ ^$name-[0-9]{8}-[0-9]{6}- ]]; then
    die "A versao nao pertence ao perfil '$name'."
  fi
  old="$HISTORY/$version"
  [[ -d "$old" && ! -L "$old" && -f "$old/.snapshot" && -f "$old/tracked.txt" ]] ||
    die "Versao historica nao encontrada: $version"
  current="$(profile_dir "$name")"
  prepare
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  temp="$(mktemp -d "$ROOT/.restaurar-versao-XXXXXXXX")"
  if ! cp -a -- "$old/." "$temp/"; then
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -rf -- "$temp"; die "Falha ao preparar a versao historica."
  fi
  archived="$(unique_archive "$HISTORY" "$name" anterior)"
  # Move ou substitui o recurso no destino definido depois das verificações anteriores.
  mv -- "$current" "$archived" ||
    { rm -rf -- "$temp"; die "Nao foi possivel arquivar a versao atual."; }
  if ! mv -- "$temp" "$current"; then
    # Move ou substitui o recurso no destino definido depois das verificações anteriores.
    mv -- "$archived" "$current" || true
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -rf -- "$temp"
    die "Falha na restauracao. Tentativa de reversao concluida."
  fi
  msg "Snapshot do perfil '$name' restaurado para $version."
  msg "Versao substituida preservada em: $archived"
  msg "O KDE em execucao NAO foi modificado. Para ativar: aplicar $name"
}

# Compara os arquivos de configuração do perfil salvo com os atuais.
compare_profile() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" dir file key group actual stored value state
  check_name "$name"; dir="$(profile_dir "$name")"
  msg "Perfil: $name | Comparacao com o KDE atual"
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if ! command -v kreadconfig6 >/dev/null 2>&1; then
    die "kreadconfig6 e necessario para comparar temas e icones."
  fi
  # Percorre os itens disponíveis, usando state como o elemento corrente de cada iteração.
  for state in "Tema global|kdeglobals|KDE|LookAndFeelPackage" "Icones|kdeglobals|Icons|Theme" "Esquema de cores|kdeglobals|General|ColorScheme" "Krema visibilidade|kremarc|General|VisibilityMode"; do
    # Lê o valor/registro sem interpretar escapes de barra invertida.
    IFS='|' read -r value file group key <<< "$state"
    actual="$(kreadconfig6 --file "$CONFIG_DIR/$file" --group "$group" --key "$key" 2>/dev/null || true)"
    # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
    if [[ -f "$dir/config/$file" ]]; then
      stored="$(kreadconfig6 --file "$dir/config/$file" --group "$group" --key "$key" 2>/dev/null || true)"
    else stored="(arquivo ausente)"; fi
    printf '%s: ativo=[%s] salvo=[%s]\n' "$value" "$actual" "$stored"
  done
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$dir/config/$PLASMA" ]] && cmp -s -- "$CONFIG_DIR/$PLASMA" "$dir/config/$PLASMA"; then
    msg "Painel: conteudo de arquivo identico ao snapshot."
  else
    msg "Painel: arquivo diferente (o Plasma pode reordenar metadados)."
  fi
  msg "Comparar nao altera nada. Use editar NOME para capturar a aparencia atual."
}

# Lista snapshots existentes e presets disponíveis sem instalar recursos.
list_profiles() {
  local dir name catalog names found=0
  local -A saved=()
  catalog="$(dirname -- "${BASH_SOURCE[0]}")/catalogo-visual-kde.sh"
  msg "Perfis salvos localmente:"
  # Percorre os itens disponíveis, usando dir como o elemento corrente de cada iteração.
  for dir in "$ROOT"/*; do
    [[ -d "$dir" && ! -L "$dir" && -f "$dir/.snapshot" && -f "$dir/tracked.txt" ]] || continue
    name="${dir##*/}"
    valid_name "$name" || continue
    saved["$name"]=1
    msg "$name (dock=$(read_metadata "$dir/info" dock)) [SALVO]"
    found=1
  done
  (( found )) || msg "Nenhum perfil visual salvo."
  msg ""
  msg "Presets disponiveis para instalacao:"
  names="$(bash "$catalog" listar-nomes)" || die "Falha ao consultar catalogo."
  found=0
  # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
  while IFS= read -r name; do
    valid_name "$name" || continue
    [[ -z "${saved[$name]+x}" ]] || continue
    msg "$name [DISPONIVEL]"
    found=1
  done <<< "$names"
  (( found )) || msg "Todos os presets do catalogo estao salvos."
  msg ""
  msg "Para registrar: bash scripts/perfis-kde.sh instalar-preset NOME"
  msg "Para registrar todos: bash scripts/perfis-kde.sh instalar-presets"
}
# Mostra o identificador visual registrado como ativo.
current_profile() {
  local name="nenhum" saved_dock="" actual_dock=""
  # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
  if [[ -f "$ACTIVE" && ! -L "$ACTIVE" ]]; then
    name="$(head -n 1 "$ACTIVE")"
    # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
    if ! valid_name "$name" || [[ ! -f "$ROOT/$name/.snapshot" ]]; then
      msg "Perfil registrado invalido ou indisponivel: $name"
      return 1
    fi
  fi
  msg "Ultimo perfil visual ativado: $name"
  actual_dock="$(dock_detect)"
  msg "Dock Krema agora: $actual_dock"
  if [[ "$name" != nenhum ]]; then
    saved_dock="$(read_metadata "$ROOT/$name/info" dock)"
    msg "Dock prevista pelo perfil: $saved_dock"
    if [[ "$saved_dock" != keep && "$saved_dock" != "$actual_dock" ]]; then
      msg "AVISO: estado atual da dock difere do perfil salvo."
    fi
  fi
  msg "Nota: esse registro indica a ultima ativacao, nao valida todas as mudancas manuais posteriores."
}
# Consulta o estado atual sem aplicar alterações.
status() {
  local active="nenhum"
  [[ ! -f "$ACTIVE" ]] || active="$(cat "$ACTIVE")"
  msg "Ultimo perfil registrado: $active (alteracoes manuais podem ter ocorrido)"
  msg "Dock Krema atual: $(dock_detect)"
  msg "Diretorio de perfis: $ROOT"
  list_profiles
}
# Exibe os metadados de um perfil salvo.
details() {
  local dir
  dir="$(profile_dir "$1")"
  msg "Perfil: $1"
  cat "$dir/info"
  msg "Arquivos: $(find "$dir/config" -type f | wc -l)"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -d "$dir/resources" ]]; then
    msg "Recursos locais: $(du -sh "$dir/resources" | cut -f1)"
  else
    msg "Recursos locais: nao incluidos"
  fi
}
# Copia recursos de tema, ícones ou wallpaper necessários ao snapshot selecionado.
copy_resources() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local dir="$1" rel
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -d "$dir/resources" ]] || return 0
  # Percorre os itens disponíveis, usando rel como o elemento corrente de cada iteração.
  for rel in "${RESOURCES[@]}"; do
    # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
    if [[ -d "$dir/resources/$rel" ]]; then
      # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
      mkdir -p -- "$DATA_DIR/$rel"
      # Nunca apaga, nem sobrescreve recursos ja instalados.
      cp -a --update=none -- "$dir/resources/$rel/." "$DATA_DIR/$rel/" ||
        die "Erro ao recuperar recursos de aparencia: $rel"
    fi
  done
}
# Recupera apenas os arquivos gerenciados listados pelo snapshot.
restore_config() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local dir="$1" mode="${2:-restore}" rel
  # Percorre os itens disponíveis, usando rel como o elemento corrente de cada iteração.
  for rel in "${FILES[@]}"; do
    # Dock keep nao deve modificar nem o estado atual de autostart.
    [[ "$rel" != "$AUTOSTART" || "$mode" != keep ]] || continue
    grep -Fxq -- "$rel" "$dir/tracked.txt" || continue
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p -- "$(dirname -- "$CONFIG_DIR/$rel")"
    # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
    if [[ -f "$dir/config/$rel" && ! -L "$dir/config/$rel" ]]; then
      # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
      cp -p -- "$dir/config/$rel" "$CONFIG_DIR/$rel" || return 1
    else
      # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de
      # destino acima.
      rm -f -- "$CONFIG_DIR/$rel" || return 1
    fi
  done
}
# Alterna o painel principal ao vivo sem remover widgets.
# Adapta o painel nativo à dock sem recriar os widgets existentes.
panel_for_dock() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local mode="$1" style="${2:-}" edge result js hiding=none
  [[ "$style" == catppuccin-mocha-videoyt || "$style" == windows11-modern ]] || style=""
  # Com dock animada, o painel nativo permanece visivel no topo.
  case "$mode" in on) edge=top ;; off) edge=bottom ;; keep) return 0 ;;
    *) die "Modo de dock invalido: $mode" ;; esac
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v busctl >/dev/null 2>&1 || die "busctl nao encontrado."
  js="(function(){
    var target=null, fallback=null;
    for(var i=0;i<panelIds.length;i++){
      var p=panelById(panelIds[i]);if(!p)continue;
      var types=p.widgetIds.map(function(id){return p.widgetById(id).type;});
      if(types.indexOf('org.kde.plasma.icontasks')>=0 ||
         types.indexOf('org.kde.plasma.taskmanager')>=0){target=p;break;}
      if(!fallback&&types.indexOf('org.kde.plasma.systemtray')>=0)fallback=p;
    }
    if(!target)target=fallback;
    if(!target)throw Error('Nenhum painel KDE principal encontrado');
    if('$mode'==='off'&&!target.widgetIds.some(function(id){
      var type=target.widgetById(id).type;
      return type==='org.kde.plasma.icontasks'||type==='org.kde.plasma.taskmanager';
    }))throw Error('Nao desligar dock sem gerenciador de tarefas');
    target.location='$edge';
    target.hiding='$hiding';
    if('$mode'==='on'){target.lengthMode='fill';}
    if('$mode'==='on' && '$style'==='catppuccin-mocha-videoyt'){target.height=28;}
    if('$mode'==='off' && '$style'==='windows11-modern'){
      target.height=48;target.alignment='center';
      // Preserve applets and pinning; add flexible space only if needed.
      var widgets=target.widgetIds.map(function(id){return target.widgetById(id);});
      var menu=widgets.find(function(w){return ['org.kde.plasma.kickoff','org.kde.plasma.kicker','org.kde.plasma.kickerdash'].indexOf(w.type)>=0;});
      var tasks=widgets.find(function(w){return ['org.kde.plasma.icontasks','org.kde.plasma.taskmanager'].indexOf(w.type)>=0;});
      if(menu&&tasks){
        var spaces=widgets.filter(function(w){return w.type==='org.kde.plasma.panelspacer';});
        while(spaces.length<2){spaces.push(target.addWidget('org.kde.plasma.panelspacer'));}
        var right=widgets.filter(function(w){return w!==menu&&w!==tasks&&w.type!=='org.kde.plasma.panelspacer';});
        var order=[spaces[0],menu,tasks,spaces[1]].concat(right,spaces.slice(2));
        order.forEach(function(w,i){w.index=i;});
      }
    }
    print('KDE_DOCK_PANEL_OK:'+target.id+':'+target.location);
  })();"
  # Apos start do plasmashell, o D-Bus pode estar ativo antes dos paineis.
  # Aguarda ate a API expor o painel, sem reiniciar o Plasma novamente.
  local tentativa
  # Percorre os itens disponíveis, usando tentativa como o elemento corrente de cada iteração.
  for tentativa in {1..20}; do
    if result="$(busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s "$js" 2>&1)" &&
       [[ "$result" == *"KDE_DOCK_PANEL_OK:"*":$edge"* ]]; then
      msg "Painel KDE: $edge ($hiding)."
      return 0
    fi
    sleep 0.35
  done
  die "Painel KDE nao ficou disponivel a tempo ($edge). Detalhe: $result"
}
# A configuracao deve ser salva depois que o processo Krema terminar.
# Aplica a política de visibilidade da Krema compatível com o layout.
krema_autohide() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local style="${1:-}" kv key value
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v kwriteconfig6 >/dev/null 2>&1 ||
    die "kwriteconfig6 nao encontrado para configurar Krema."
  for kv in Edge=1 VisibilityMode=1 RevealTriggerLocation=0 Floating=true \
            FloatingMarginReference=0 FloatingMargin=8 ShowDelay=100 \
            HideDelay=700 ReserveScreenSpace=false; do
    key="${kv%%=*}"
    value="${kv#*=}"
    # Seleciona a implementação aplicável ao valor de "$value"; os demais casos seguem os seus
    # próprios caminhos.
    case "$value" in true|false)
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kremarc --group General --key "$key" --type bool "$value" ||
        die "Falha ao salvar $key=$value" ;;
      *)
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kremarc --group General --key "$key" --type int "$value" ||
        die "Falha ao salvar $key=$value" ;;
    esac
  done
  if [[ "$style" == catppuccin-mocha-videoyt ]]; then
    # AutoHide (1) is already set above. DodgeWindows (2) changes
    # visibility with overlapping windows and is not the intended preset.
    # Explicitly restore the hover animation after loading older snapshots.
    for kv in IconSize=36 IconSpacing=4 CornerRadius=12 BackgroundStyle=2 ZoomStyle=0 ZoomAnimationPreset=0; do
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kremarc --group General --key "${kv%%=*}" --type int "${kv#*=}" || die "Falha ao ajustar dock Catppuccin."
    done
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key MaxZoomFactor 1.5
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key BackgroundOpacity 0.85
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key IconOpacityActive 1.0
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key IconOpacityInactive 1.0
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key IconOpacityMinimized 0.85
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key DodgeActiveOnly --type bool false
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key UseSystemColor --type bool false
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key UseAccentColor --type bool false
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key TintColor "#313244"
  fi
}
# Liga ou desliga a dock de forma coordenada com o painel nativo.
dock_switch() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local mode="$1" source_dir="${2:-}" style="${3:-}" file="$CONFIG_DIR/$AUTOSTART"
  # Seleciona a implementação aplicável ao valor de "$mode"; os demais casos seguem os seus próprios
  # caminhos.
  case "$mode" in
    off)
      # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
      if [[ -f "$file" ]] &&
         ! grep -q '^X-Linux-Hybrid-Managed=true$' "$file" &&
         ! grep -q '^X-Kubuntu-Hybrid-Managed=true$' "$file"; then
        # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de
        # backup/atualização.
        cp -p -- "$file" "$ROOT/.krema-autostart-user.desktop"
      fi
      # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
      mkdir -p -- "$(dirname -- "$file")"
      printf '[Desktop Entry]\nType=Application\nName=Krema\nHidden=true\nX-Linux-Hybrid-Managed=true\n' > "$file"
      pkill -x -u "$(id -u)" krema 2>/dev/null || true
      msg "Krema desligada e autostart desativado."
      ;;
    on)
      [[ "${XDG_SESSION_TYPE:-}" == wayland ]] ||
        die "Este modo da Krema requer Wayland."
      # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
      # seguinte.
      command -v krema >/dev/null 2>&1 || die "Krema nao instalada."
      # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
      if [[ -f "$file" ]] &&
         { grep -q '^X-Linux-Hybrid-Managed=true$' "$file" ||
           grep -q '^X-Kubuntu-Hybrid-Managed=true$' "$file"; }; then
        # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
        if [[ -f "$ROOT/.krema-autostart-user.desktop" ]]; then
          # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de
          # backup/atualização.
          cp -p -- "$ROOT/.krema-autostart-user.desktop" "$file"
        # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
        elif [[ -f "$LEGACY/autostart-anterior.desktop" ]]; then
          # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de
          # backup/atualização.
          cp -p -- "$LEGACY/autostart-anterior.desktop" "$file"
        else
          # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de
          # destino acima.
          rm -f -- "$file"
        fi
      fi
      if pgrep -x -u "$(id -u)" krema >/dev/null 2>&1; then
        pkill -x -u "$(id -u)" krema 2>/dev/null || true
        local tentativa
        # Percorre os itens disponíveis, usando tentativa como o elemento corrente de cada iteração.
        for tentativa in 1 2 3 4 5 6 7 8 9 10; do
          pgrep -x -u "$(id -u)" krema >/dev/null 2>&1 || break
          sleep 0.2
        done
        pgrep -x -u "$(id -u)" krema >/dev/null 2>&1 &&
          die "Krema nao encerrou; nova instancia nao sera iniciada."
        if [[ -n "$source_dir" ]]; then
          # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos
          # inesperados.
          if [[ -f "$source_dir/config/kremarc" && ! -L "$source_dir/config/kremarc" ]]; then
            # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de
            # backup/atualização.
            cp -p -- "$source_dir/config/kremarc" "$CONFIG_DIR/kremarc" ||
              die "Falha ao recuperar configuracao original Krema."
          else
            # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de
            # destino acima.
            rm -f -- "$CONFIG_DIR/kremarc"
          fi
        fi
      fi
      krema_autohide "$style"
      (nohup krema >/dev/null 2>&1 </dev/null &)
      msg "Krema: auto-hide na borda inferior; ativacao pelo cursor."
      ;;
    keep) ;;
    *) die "Modo de dock invalido: $mode" ;;
  esac
}
# Alterna a dock sem reaplicar arquivos de perfil, salvando backup primeiro.
# Consulta/altera a dock do perfil ativo, conforme o argumento.
dock_current() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local mode="$1" backup style="" active_name=""
  check_user; check_kde
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$mode" == on || "$mode" == off ]] || die "Uso: dock on|off"
  if [[ "$mode" == on ]]; then
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "${XDG_SESSION_TYPE:-}" == wayland ]] || die "Krema exige Wayland."
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    command -v krema >/dev/null 2>&1 || die "Krema nao instalada."
  fi
  # Consulta ou altera somente a unidade systemd explicitamente indicada.
  systemctl --user is-active --quiet plasma-plasmashell.service ||
    die "Plasma Shell nao esta ativo."
  prepare
  backup="$HISTORY/antes-dock-$mode-$(date +%Y%m%d-%H%M%S)-${BASHPID}"
  capture "$backup" "$(dock_detect)" 0 rollback
  msg "Backup automatico: $backup"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$ACTIVE" ]]; then
    active_name="$(head -n1 "$ACTIVE")"
    if [[ "$active_name" == catppuccin-mocha-videoyt ]]; then style="$active_name"; fi
  fi
  panel_for_dock "$mode" "$style"
  dock_switch "$mode" "" "$style"
  msg "Modo dock=$mode aplicado sem modificar o perfil salvo."
}
# Valida o snapshot, captura estado atual, recupera configuração e tenta reversão se houver falha.
apply_profile() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" dry="$2" custom_dir="${3:-}" override="${4:-}" dir dock origin backup
  check_user; check_name "$name"
  if [[ -n "$custom_dir" ]]; then
    [[ -d "$custom_dir" && ! -L "$custom_dir" && -f "$custom_dir/.snapshot" ]] ||
      die "Backup de recuperacao invalido."
    dir="$custom_dir"
  else
    dir="$(profile_dir "$name")"
  fi
  dock="$(read_metadata "$dir/info" dock)"
  # Seleciona a implementação aplicável ao valor de "$dock"; os demais casos seguem os seus próprios
  # caminhos.
  case "$dock" in on|off|keep) ;; *) die "Snapshot com modo de dock invalido."; esac
  if [[ -n "$override" ]]; then
    # Seleciona a implementação aplicável ao valor de "$override"; os demais casos seguem os seus
    # próprios caminhos.
    case "$override" in on|off|keep) dock="$override" ;; *) die "Override de dock invalido: $override";; esac
  fi
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ "$dock" == "off" ]] && [[ -f "$dir/config/$PLASMA" ]] &&
     grep -Eq '^\[Containments\]\[[0-9]+\]' "$dir/config/$PLASMA" &&
     ! grep -Eq "plugin=org.kde.plasma.(icontasks|taskmanager)" "$dir/config/$PLASMA"; then
    die "Perfil sem gerenciador de tarefas. Nao e seguro desativar a dock: restaure primeiro um painel com icontasks ou mantenha --dock on."
  fi
  origin="$(read_metadata "$dir/info" user_home)"
  msg "Aplicar '$name': KDE Plasma, cores, efeitos e dock=$dock"
  [[ -z "$origin" || "$origin" == "$HOME" ]] ||
    msg "AVISO: perfil salvo em outro HOME ($origin); revise caminhos de wallpaper/widgets."
  if [[ "$dry" == 1 ]]; then
    msg "SIMULACAO: arquivos gerenciados:"; cat "$dir/tracked.txt"
    msg "SIMULACAO: nenhum arquivo alterado."; return 0
  fi
  check_kde
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v systemctl >/dev/null 2>&1 || die "systemctl nao encontrado."
  # Consulta ou altera somente a unidade systemd explicitamente indicada.
  systemctl --user is-active --quiet plasma-plasmashell.service ||
    die "Plasma Shell nao esta ativo via systemd; nenhuma alteracao realizada."
  prepare
  local rel
  # Percorre os itens disponíveis, usando rel como o elemento corrente de cada iteração.
  for rel in "${FILES[@]}"; do
    [[ ! -L "$CONFIG_DIR/$rel" ]] ||
      die "Arquivo de configuracao e um symlink ($CONFIG_DIR/$rel). Nao alterarei atalhos externos."
  done
  backup="$HISTORY/antes-$name-$(date +%Y%m%d-%H%M%S)-${BASHPID}"
  capture "$backup" "$(dock_detect)" 0 rollback
  msg "Backup automatico: $backup"
  copy_resources "$dir"
  # Consulta ou altera somente a unidade systemd explicitamente indicada.
  systemctl --user stop plasma-plasmashell.service ||
    die "Falha ao parar o Plasma; configuracoes originais preservadas."
  if ! restore_config "$dir" "$dock"; then
    msg "Falha ao restaurar; tentando reverter..."
    restore_config "$backup" || true
    # Consulta ou altera somente a unidade systemd explicitamente indicada.
    systemctl --user start plasma-plasmashell.service || true
    die "Restauracao interrompida; veja backup: $backup"
  fi
  # Refresh catalog appearance even when the snapshot predates the recipe.
  local appearance_recipe appearance_icons appearance_style appearance_colors appearance_look appearance_decoration
  appearance_recipe="$(read_metadata "$dir/info" catalog_recipe)"
  if [[ -z "$custom_dir" ]]; then
    # Seleciona a implementação aplicável ao valor de "$appearance_recipe"; os demais casos seguem
    # os seus próprios caminhos.
    case "$appearance_recipe" in
      sweet-kde-videoyt)
        appearance_icons=candy-icons; appearance_style=Sweet; appearance_colors=Sweet
        appearance_look=Sweet; appearance_decoration=__aurorae__svg__Sweet-Dark ;;
      catppuccin-mocha-videoyt)
        appearance_icons=Tela-dark; appearance_style=default; appearance_colors=CatppuccinMochaMauve
        appearance_look=Catppuccin-Mocha-Mauve; appearance_decoration=__aurorae__svg__CatppuccinMocha-Classic ;;
      *) appearance_icons= ;;
    esac
    if [[ -n "$appearance_icons" ]]; then
      # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
      if [[ ! -f "$DATA_DIR/icons/$appearance_icons/index.theme" && ! -f "$HOME/.icons/$appearance_icons/index.theme" && ! -f "/usr/share/icons/$appearance_icons/index.theme" ]]; then
        msg "AVISO: tema de icones $appearance_icons ausente; execute instalar-preset $appearance_recipe."
        appearance_icons=breeze
      fi
      if ! (
        # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
        kwriteconfig6 --file "$CONFIG_DIR/kdeglobals" --group KDE --key LookAndFeelPackage "$appearance_look" &&
        # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
        kwriteconfig6 --file "$CONFIG_DIR/kdeglobals" --group Icons --key Theme "$appearance_icons" &&
        # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
        kwriteconfig6 --file "$CONFIG_DIR/kdeglobals" --group General --key ColorScheme "$appearance_colors" &&
        # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
        kwriteconfig6 --file "$CONFIG_DIR/plasmarc" --group Theme --key name "$appearance_style" &&
        # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
        kwriteconfig6 --file "$CONFIG_DIR/kwinrc" --group org.kde.kdecoration2 --key library org.kde.kwin.aurorae &&
        # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
        kwriteconfig6 --file "$CONFIG_DIR/kwinrc" --group org.kde.kdecoration2 --key theme "$appearance_decoration"
      ); then
        restore_config "$backup" || true
        # Consulta ou altera somente a unidade systemd explicitamente indicada.
        systemctl --user start plasma-plasmashell.service || true
        die "Falha ao atualizar aparencia do preset; backup: $backup"
      fi
      # Rebuild only the user's KDE icon cache while Plasma Shell is stopped.
      rm -f -- "${XDG_CACHE_HOME:-$HOME/.cache}/icon-cache.kcache" || true
    fi
  fi
  # Snapshots Layan antigos podem apontar para Tela-dark sem os recursos.
  # Corrige somente a configuracao ativa, preservando o snapshot original.
  if [[ "$name" == layan-minimalist-modern ]] &&
     [[ "$(kreadconfig6 --file "$CONFIG_DIR/kdeglobals" --group Icons --key Theme 2>/dev/null || true)" == Tela-dark ]] &&
     [[ ! -f "$DATA_DIR/icons/Tela-dark/index.theme" && ! -f "$HOME/.icons/Tela-dark/index.theme" && ! -f /usr/share/icons/Tela-dark/index.theme ]]; then
    msg "AVISO: Tela-dark ausente; usando Breeze. Execute instalar-preset $name para reparar."
    if ! kwriteconfig6 --file "$CONFIG_DIR/kdeglobals" --group Icons --key Theme breeze; then
      restore_config "$backup" || true
      # Consulta ou altera somente a unidade systemd explicitamente indicada.
      systemctl --user start plasma-plasmashell.service || true
      die "Falha ao configurar icones; backup: $backup"
    fi
  fi
  # Apply the common button layout only on activation, not exact rollback.
  if [[ -z "$custom_dir" ]]; then
    if ! (kwriteconfig6 --file "$CONFIG_DIR/kwinrc" --group org.kde.kdecoration2 --key ButtonsOnLeft "" &&
          # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
          kwriteconfig6 --file "$CONFIG_DIR/kwinrc" --group org.kde.kdecoration2 --key ButtonsOnRight IAX); then
      restore_config "$backup" || true
      # Consulta ou altera somente a unidade systemd explicitamente indicada.
      systemctl --user start plasma-plasmashell.service || true
      die "Falha ao configurar botoes; backup: $backup"
    fi
  fi
  if ! systemctl --user start plasma-plasmashell.service; then
    msg "Plasma nao iniciou; tentando reverter..."
    restore_config "$backup" || true
    # Consulta ou altera somente a unidade systemd explicitamente indicada.
    systemctl --user start plasma-plasmashell.service || true
    die "Nao foi possivel ativar o perfil; backup: $backup"
  fi
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v qdbus6 >/dev/null 2>&1; then
    # Envia a operação ao componente da sessão gráfica por D-Bus.
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true
  fi
  # Activations default to dark; exact rollback is not a new activation.
  if [[ -z "$custom_dir" ]]; then
    kde_dark_mode "$CONFIG_DIR" || msg "AVISO: confira o esquema escuro em Configuracoes > Cores."
  fi
  # Only catalog recipes receive a fixed wallpaper. Personal snapshots and
  # rollback retain their own per-monitor and lock-screen settings.
  local recipe wallpaper
  recipe="$(read_metadata "$dir/info" catalog_recipe)"
  if [[ -z "$custom_dir" && -n "$recipe" ]]; then
    if wallpaper="$(kde_wallpaper_resolve "$recipe" "$DATA_DIR")"; then
      if kde_wallpaper_apply "$wallpaper" "$CONFIG_DIR"; then
        msg "Wallpaper: $wallpaper (desktop e bloqueio)"
      else
        msg "AVISO: nao foi possivel aplicar wallpaper; confira desktop e bloqueio."
      fi
    else
      msg "AVISO: wallpaper do preset indisponivel; confira os recursos instalados."
    fi
  fi
  local dock_style="$appearance_recipe"
  if [[ -z "$custom_dir" && "$name" == catppuccin-mocha-videoyt ]]; then dock_style="$name"; fi
  panel_for_dock "$dock" "$dock_style"
  dock_switch "$dock" "$dir" "$dock_style"
  # Perfis especiais podem manter a Krema sempre visivel como na referencia visual.
  # O comportamento padrao (auto-hide) dos demais perfis permanece inalterado.
  if [[ "$dock" == on && "$(read_metadata "$dir/info" dock_visibility)" == always ]]; then
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key VisibilityMode --type int 0
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file kremarc --group General --key ReserveScreenSpace --type bool true
    pkill -x -u "$(id -u)" krema 2>/dev/null || true
    (nohup krema >/dev/null 2>&1 </dev/null &)
    msg "Krema: visivel permanentemente conforme perfil salvo."
  fi
  printf '%s\n' "$name" > "$ACTIVE"
  # Apos restaurar kremarc do snapshot, fixar o clique para minimizar em
  # qualquer perfil visual, inclusive quando a dock estiver desligada.
  if [[ -f "$(dirname "${BASH_SOURCE[0]}")/configurar-clique-krema.sh" ]]; then
    bash "$(dirname "${BASH_SOURCE[0]}")/configurar-clique-krema.sh" --apply ||
      msg "AVISO: nao foi possivel configurar o clique de minimizar na Krema."
  fi
  # Atalhos comuns aos visuais, sem depender de snapshot feito em outra maquina.
  if [[ -f "$CONFIG_DIR/kglobalshortcutsrc" && -f "$(dirname "${BASH_SOURCE[0]}")/atalhos-windows-kde.sh" ]]; then
    bash "$(dirname "${BASH_SOURCE[0]}")/atalhos-windows-kde.sh" --apply ||
      msg "AVISO: confira atalhos globais em Configuracoes > Atalhos."
  fi
  msg "Perfil '$name' aplicado. Saia e entre na sessao caso temas/efeitos nao atualizem."
}
# Aplica o backup visual automático mais recente sem apagar histórico.
restore_latest() {
  local folder last=""
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -d "$HISTORY" ]] || die "Nenhum backup de seguranca existe."
  # Percorre os itens disponíveis, usando folder como o elemento corrente de cada iteração.
  for folder in "$HISTORY"/antes-*; do
    [[ -d "$folder" && ! -L "$folder" && -f "$folder/.snapshot" ]] || continue
    if [[ -z "$last" || "$folder" -nt "$last" ]]; then last="$folder"; fi
  done
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -n "$last" ]] || die "Nenhum backup automatico encontrado."
  msg "Restaurando configuracoes de: $last"
  apply_profile recuperado 0 "$last"
}
# Importa snapshots antigos de layout para o gerenciador atual.
import_legacy() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" source_dir dst tmp rel dock
  check_user; check_name "$name"
  # Seleciona a implementação aplicável ao valor de "$name"; os demais casos seguem os seus próprios
  # caminhos.
  case "$name" in original) dock=off ;; personalizada) dock=on ;; *)
    die "Importacao legada disponivel apenas para original ou personalizada." ;;
  esac
  source_dir="$LEGACY/$name"
  [[ -f "$source_dir/.snapshot" ]] ||
    die "Snapshot legado nao encontrado: $source_dir"
  prepare
  dst="$ROOT/$name"
  [[ ! -e "$dst" ]] ||
    die "O perfil '$name' ja existe; importacao nao ira sobrescreve-lo."
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  tmp="$(mktemp -d "$ROOT/.import-XXXXXXXX")"
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p -- "$tmp/config"
  : > "$tmp/tracked.txt"
  # Percorre os itens disponíveis, usando rel como o elemento corrente de cada iteração.
  for rel in "$PLASMA" plasmashellrc kremarc; do
    printf '%s\n' "$rel" >> "$tmp/tracked.txt"
    [[ ! -f "$source_dir/$rel" ]] ||
      # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
      cp -p -- "$source_dir/$rel" "$tmp/config/$rel"
  done
  printf 'format=1\ncreated=%s\nuser_home=%s\ndock=%s\nkind=legacy\nresources=0\n' \
    "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$HOME" "$dock" > "$tmp/info"
  : > "$tmp/.snapshot"
  # Move ou substitui o recurso no destino definido depois das verificações anteriores.
  mv -- "$tmp" "$dst"
  msg "Perfil legado '$name' importado. Arquivos de tema extras nao estavam no backup antigo."
}

# Seleciona a implementação aplicável ao valor de "${1:---help}"; os demais casos seguem os seus
# próprios caminhos.
case "${1:---help}" in
  --help|-h|ajuda) usage ;;
  catalogo)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 1 ]] || die "Uso: catalogo"
    bash "$(dirname -- "${BASH_SOURCE[0]}")/catalogo-visual-kde.sh" listar ;;
  instalar-preset)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 2 || ( "$#" == 3 && "$3" == --dry-run ) ]] || die "Uso: instalar-preset NOME [--dry-run]"
    bash "$(dirname -- "${BASH_SOURCE[0]}")/catalogo-visual-kde.sh" instalar "${@:2}" ;;
  instalar-presets)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 1 || ( "$#" == 2 && "$2" == --dry-run ) ]] || die "Uso: instalar-presets [--dry-run]"
    bash "$(dirname -- "${BASH_SOURCE[0]}")/catalogo-visual-kde.sh" instalar-todos "${@:2}" ;;
  listar) list_profiles ;;
  atual) [[ "$#" == 1 ]] || die "Uso: atual"; current_profile ;;
  status) status ;;
  detalhes)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 2 ]] || die "Uso: detalhes NOME"
    details "$2" ;;
  salvar|atualizar|criar|editar)
    # Verifica a expressão numérica antes de entrar nas próximas etapas.
    (( $# >= 2 )) || die "Informe o nome do perfil."
    operation="$1"; name="$2"; assets=0; dock=auto; shift 2
    while (($#)); do
      # Seleciona a implementação aplicável ao valor de "$1"; os demais casos seguem os seus
      # próprios caminhos.
      case "$1" in
        --recursos) assets=1; shift ;;
        --dock)
          # Verifica a expressão numérica antes de entrar nas próximas etapas.
          (( $# >= 2 )) || die "--dock exige on|off|keep."
          dock="$2"; shift 2 ;;
        *) die "Opcao nao reconhecida: $1" ;;
      esac
    done
    # Seleciona a implementação aplicável ao valor de "$dock"; os demais casos seguem os seus
    # próprios caminhos.
    case "$dock" in auto|on|off|keep) ;; *) die "--dock deve ser on|off|keep." ;; esac
    if [[ "$assets" == 1 ]]; then
      msg "AVISO: --recursos copia temas, icones e wallpapers de usuario. Pode consumir bastante espaco."
    fi
    if [[ "$operation" == atualizar || "$operation" == editar ]]; then
      save_profile "$name" 1 "$assets" "$dock"
    else
      save_profile "$name" 0 "$assets" "$dock"
    fi
    ;;
  duplicar)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 3 ]] || die "Uso: duplicar ORIGEM DESTINO"
    clone_profile "$2" "$3" ;;
  renomear)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 3 ]] || die "Uso: renomear ANTIGO NOVO"
    rename_profile "$2" "$3" ;;
  excluir)
    [[ "$#" == 2 || ( "$#" == 3 && "$3" == --yes ) ]] ||
      die "Uso: excluir NOME [--yes]"
    delete_profile "$2" "$([[ "${3:-}" == --yes ]] && echo 1 || echo 0)" ;;
  lixeira)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 1 ]] || die "Uso: lixeira"
    show_trash ;;
  restaurar-excluido)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 2 ]] || die "Uso: restaurar-excluido NOME"
    restore_deleted "$2" ;;
  historico)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 2 ]] || die "Uso: historico NOME"
    show_history "$2" ;;
  restaurar-versao)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 3 ]] || die "Uso: restaurar-versao NOME ID_VERSAO"
    restore_version "$2" "$3" ;;
  comparar)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 2 ]] || die "Uso: comparar NOME"
    compare_profile "$2" ;;
  aplicar)
    # Verifica a expressão numérica antes de entrar nas próximas etapas.
    (( $# >= 2 )) || die "Uso: aplicar NOME [--dock on|off|keep] [--dry-run]"
    profile_name="$2"; shift 2
    apply_dry=0; apply_dock=""
    while (($#)); do
      # Seleciona a implementação aplicável ao valor de "$1"; os demais casos seguem os seus
      # próprios caminhos.
      case "$1" in
        --dry-run) apply_dry=1; shift ;;
        --dock)
          # Verifica a expressão numérica antes de entrar nas próximas etapas.
          (( $# >= 2 )) || die "--dock exige on|off|keep."
          apply_dock="$2"; shift 2 ;;
        *) die "Opcao inesperada: $1. Uso: aplicar NOME [--dock on|off|keep] [--dry-run]" ;;
      esac
    done
    # Seleciona a implementação aplicável ao valor de "$apply_dock"; os demais casos seguem os seus
    # próprios caminhos.
    case "$apply_dock" in ""|on|off|keep) ;; *) die "--dock exige on|off|keep." ;; esac
    apply_profile "$profile_name" "$apply_dry" "" "$apply_dock" ;;
  dock)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 2 ]] || die "Uso: dock on|off"
    dock_current "$2" ;;
  restaurar-ultimo)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 1 ]] || die "Uso: restaurar-ultimo"
    restore_latest ;;
  importar-legado)
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "$#" == 2 ]] || die "Uso: importar-legado original|personalizada"
    import_legacy "$2" ;;
  *) die "Comando desconhecido. Use --help." ;;
esac
