#!/usr/bin/env bash
# Fluxo legado de alternância entre layout original e personalizado do KDE; captura painel e
# gerencia Krema.
# Alterna KDE original e visual personalizado (painel superior + Krema).
# Kubuntu 26.04 / Plasma 6. Executar na sessao KDE, sem sudo.
set -Eeuo pipefail

# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}"
STATE_DIR="$DATA_DIR/kubuntu-hybrid/perfis-alternancia"
PLASMA="$CONFIG_DIR/plasma-org.kde.plasma.desktop-appletsrc"
SHELLRC="$CONFIG_DIR/plasmashellrc"
AUTOSTART="$CONFIG_DIR/autostart/com.bhyoo.krema.autostart.desktop"
ORIGINAL="$STATE_DIR/original"
PERSONAL="$STATE_DIR/personalizada"
ACTIVE="$STATE_DIR/perfil-ativo"
PERFIL_SCRIPT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/perfil-barra-atual-kde.sh"
FILES=(plasma-org.kde.plasma.desktop-appletsrc plasmashellrc kremarc)
MARKER="X-Kubuntu-Hybrid-Managed=true"

# Emite erro e interrompe a execução antes de prosseguir com o layout.
erro() { printf 'ERRO: %s\n' "$*" >&2; exit 1; }
# Exibe os comandos disponíveis e seus efeitos.
ajuda() {
  cat <<'TXT'
Uso: bash scripts/alternar-barra-kde.sh COMANDO
  status           Exibe o perfil ativo e backups disponiveis
  salvar-original  Salva o painel KDE original ANTES de personalizar
  backup           Salva o layout personalizado atual
  original         Recupera o KDE tradicional e desliga Krema
  personalizada    Recupera o personalizado ou configura na primeira vez

No Kubuntu novo, rode salvar-original antes de personalizada.
Se nao existir copia do original, original recria os paineis do KDE
(removendo layouts/widgets atuais, previamente copiados como backup).
Trocar de perfil pode exigir logout/login.
TXT
}

# Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
[[ "$EUID" -ne 0 ]] || erro "Execute como usuario normal, sem sudo."
# Seleciona a implementação aplicável ao valor de "${1:-ajuda}"; os demais casos seguem os seus
# próprios caminhos.
case "${1:-ajuda}" in ajuda|--help|-h) ajuda; exit 0;; esac
[[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* || "${XDG_CURRENT_DESKTOP:-}" == *Plasma* ]] ||
  erro "Inicie a sessao KDE Plasma para alternar perfis."
# Valida a dependência executável antes de prosseguir; o status da consulta decide a ação seguinte.
command -v systemctl >/dev/null || erro "systemctl nao encontrado."

# Valida sessão e prepara diretórios/recursos necessários antes de alterar o desktop.
preparar() { mkdir -p -- "$STATE_DIR" "$CONFIG_DIR/autostart"; }
# Salva configuração atual nos arquivos de snapshot previstos.
snapshot() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local dir="$1" nome
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p -- "$dir"
  # Percorre os itens disponíveis, usando nome como o elemento corrente de cada iteração.
  for nome in "${FILES[@]}"; do
    # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
    if [[ -f "$CONFIG_DIR/$nome" ]]; then
      # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
      cp -p -- "$CONFIG_DIR/$nome" "$dir/$nome"
    else
      # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de
      # destino acima.
      rm -f -- "$dir/$nome"
    fi
  done
  : > "$dir/.snapshot"
}
# Identifica se o layout original ou personalizado está ativo.
estado() {
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$ACTIVE" ]]; then
    local salvo
    salvo="$(cat "$ACTIVE")"
    if [[ "$salvo" == original || "$salvo" == personalizada ]]; then
      echo "$salvo"; return
    fi
  fi
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if { [[ -f "$PLASMA" ]] && grep -q '^hybridRole=toolbar$' "$PLASMA"; } ||
     pgrep -x krema >/dev/null 2>&1; then
    echo personalizada
  else
    echo original
  fi
}
# Lista ou preserva versões anteriores da configuração.
historico() {
  local p="$STATE_DIR/historico/$(date +%Y%m%d-%H%M%S)-$$"
  snapshot "$p"
  echo "Copia de seguranca: $p"
}
# Desabilita a dock gerenciada e seu início automático conforme o modo selecionado.
desligar_dock() {
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$AUTOSTART" ]] && ! grep -Fq "$MARKER" "$AUTOSTART"; then
    # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
    cp -p -- "$AUTOSTART" "$STATE_DIR/autostart-anterior.desktop"
  fi
  cat > "$AUTOSTART" <<'TXT'
[Desktop Entry]
Type=Application
Name=Krema
Hidden=true
X-Kubuntu-Hybrid-Managed=true
TXT
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v pkill >/dev/null && pkill -x -u "$(id -u)" krema 2>/dev/null || true
}
# Configura/inicia a dock gerenciada na sessão atual.
ligar_dock() {
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$STATE_DIR/autostart-anterior.desktop" ]]; then
    # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
    cp -p -- "$STATE_DIR/autostart-anterior.desktop" "$AUTOSTART"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  elif [[ -f "$AUTOSTART" ]] && grep -Fq "$MARKER" "$AUTOSTART"; then
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -f -- "$AUTOSTART"
  fi
}
# Troca a configuração do painel de maneira coordenada com a sessão Plasma.
trocar_plasma() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local modo="$1" dir="${2:-}" nome
  # Consulta ou altera somente a unidade systemd explicitamente indicada.
  systemctl --user stop plasma-plasmashell.service ||
    erro "Nao foi possivel parar o Plasma; configuracoes preservadas."
  if [[ "$modo" == restaurar ]]; then
    # Percorre os itens disponíveis, usando nome como o elemento corrente de cada iteração.
    for nome in "${FILES[@]}"; do
      # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
      if [[ -f "$dir/$nome" ]]; then
        # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de
        # backup/atualização.
        cp -p -- "$dir/$nome" "$CONFIG_DIR/$nome"
      else
        # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de
        # destino acima.
        rm -f -- "$CONFIG_DIR/$nome"
      fi
    done
  else
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -f -- "$PLASMA" "$SHELLRC"
  fi
  # Consulta ou altera somente a unidade systemd explicitamente indicada.
  systemctl --user start plasma-plasmashell.service ||
    erro "Plasma nao reiniciou; faca logout/login. Os backups permanecem salvos."
}
# Apresenta o estado observado do painel e da dock.
mostrar_status() {
  echo "Perfil detectado: $(estado)"
  # Percorre os itens disponíveis, usando par como o elemento corrente de cada iteração.
  for par in "Original:$ORIGINAL" "Personalizada:$PERSONAL"; do
    local nome="${par%%:*}" dir="${par#*:}"
    # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
    if [[ -f "$dir/.snapshot" ]]; then echo "$nome: salvo"; else echo "$nome: nao salvo"; fi
  done
  if pgrep -x krema >/dev/null 2>&1; then echo 'Krema: ativa'; else echo 'Krema: inativa'; fi
  echo "Backups: $STATE_DIR"
}
# Preserva a primeira cópia do layout original antes de modificá-lo.
salvar_original() {
  [[ "$(estado)" == original ]] ||
    erro "Visual atual parece personalizado. Salve o original em uma instalacao KDE limpa."
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -s "$PLASMA" ]] || erro "O Plasma ainda nao criou um painel. Inicie a sessao KDE."
  snapshot "$ORIGINAL"
  echo original > "$ACTIVE"
  echo "KDE original salvo em $ORIGINAL"
}
# Guarda o layout personalizado existente.
salvar_personal() {
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -s "$PLASMA" ]] || erro "Configuracao Plasma ausente."
  snapshot "$PERSONAL"
  echo personalizada > "$ACTIVE"
  echo "Personalizacao salva em $PERSONAL"
}
# Recupera o layout original salvo e desliga a dock.
ativar_original() {
  local atual
  preparar
  atual="$(estado)"
  if [[ "$atual" == original ]]; then
    [[ -f "$ORIGINAL/.snapshot" || ! -s "$PLASMA" ]] || snapshot "$ORIGINAL"
    desligar_dock
    echo original > "$ACTIVE"
    echo "Perfil original ja ativo; Krema desativada."
    return
  fi
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ -s "$PLASMA" ]] || erro "Arquivo Plasma ausente."
  snapshot "$PERSONAL"
  historico
  desligar_dock
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$ORIGINAL/.snapshot" ]]; then
    trocar_plasma restaurar "$ORIGINAL"
  else
    echo "Sem copia do original: solicitando layout padrao KDE."
    trocar_plasma resetar
  fi
  echo original > "$ACTIVE"
  echo "Perfil KDE original selecionado."
}
# Ativa a cópia personalizada e configura a dock.
ativar_personal() {
  local atual
  preparar
  atual="$(estado)"
  [[ -f "$PERFIL_SCRIPT" ]] ||
    erro "Arquivo complementar nao encontrado: $PERFIL_SCRIPT (baixe o repo completo)."
  if [[ "$atual" == personalizada ]]; then
    echo "Perfil personalizado ja ativo."
    bash "$PERFIL_SCRIPT" instalar-dock
    return
  fi
  [[ -s "$PLASMA" || -f "$PERSONAL/.snapshot" ]] ||
    erro "Entre no KDE e aguarde a criacao do painel, ou restaure um backup salvo."
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -f "$ORIGINAL/.snapshot" && -s "$PLASMA" ]]; then
    snapshot "$ORIGINAL"
    echo "Snapshot original salvo automaticamente."
  fi
  historico
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$PERSONAL/.snapshot" ]]; then
    trocar_plasma restaurar "$PERSONAL"
    ligar_dock
    bash "$PERFIL_SCRIPT" instalar-dock
    echo "Personalizacao salva restaurada."
  else
    ligar_dock
    bash "$PERFIL_SCRIPT" aplicar
    snapshot "$PERSONAL"
    echo "Primeira personalizacao criada e salva."
  fi
  echo personalizada > "$ACTIVE"
  echo "Perfil personalizado selecionado. Faca logout/login se necessario."
}

# Seleciona a implementação aplicável ao valor de "${1:-}"; os demais casos seguem os seus próprios
# caminhos.
case "${1:-}" in
  status) mostrar_status ;;
  salvar-original) preparar; salvar_original ;;
  backup) preparar; salvar_personal ;;
  original) ativar_original ;;
  personalizada) ativar_personal ;;
  *) erro "Comando desconhecido: $1. Use --help." ;;
esac
