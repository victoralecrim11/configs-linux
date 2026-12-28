#!/usr/bin/env bash
# Diagnóstico somente leitura de memória e boot; otimização opcional e reversível de serviços
# específicos.
# Diagnostico somente leitura por padrao; otimizacao explicita, reversivel, sem parar processos.
set -Eeuo pipefail
export LC_ALL=C
mode="${1:-diagnosticar}"
if (($#)); then shift; fi
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/ram"
# Grupos fechados, intencionalmente sem rede, sessao, audio, atualizacoes,
# seguranca, energia, armazenamento, login, CopyQ ou gestos.
groups=(docker impressao descoberta bluetooth)
# Retorna as unidades systemd opcionalmente gerenciadas pelo grupo escolhido.
group_units() {
  # Seleciona a implementação aplicável ao valor de "$1"; os demais casos seguem os seus próprios
  # caminhos.
  case "$1" in
    docker) printf '%s\n' docker.service docker.socket ;;
    impressao) printf '%s\n' cups.service cups.socket cups.path cups-browsed.service ;;
    descoberta) printf '%s\n' avahi-daemon.service avahi-daemon.socket ;;
    bluetooth) printf '%s\n' bluetooth.service ;;
    *) return 1 ;;
  esac
}
# Explica por que o grupo de serviços é candidato a início manual.
group_reason() {
  # Seleciona a implementação aplicável ao valor de "$1"; os demais casos seguem os seus próprios
  # caminhos.
  case "$1" in
    docker) echo 'Docker Engine: containers com reinicio automatico nao iniciarao no boot; containerd preservado.' ;;
    impressao) echo 'CUPS: impressoras locais/em rede e descoberta de impressoras podem deixar de funcionar.' ;;
    descoberta) echo 'Avahi: descoberta mDNS/Bonjour, nomes .local e dispositivos de rede podem deixar de funcionar.' ;;
    bluetooth) echo 'Bluetooth: fones, mouse, teclado e outros dispositivos podem deixar de conectar.' ;;
  esac
}
# Filtra as unidades atualmente habilitadas.
enabled_units() {
  local unit status
  # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
  while IFS= read -r unit; do
    status="$(systemctl is-enabled "$unit" 2>/dev/null || true)"
    # Somente enabled persistente: nao modifique static, alias, runtime ou masked.
    [[ "$status" == enabled ]] && printf '%s\n' "$unit"
  done < <(group_units "$1")
  return 0
}
# Confirma se o gerenciador systemd pode ser consultado.
available_systemd() {
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v systemctl >/dev/null && [[ "$(systemctl show -p Version --value 2>/dev/null)" != "" ]]
}
# Imprime o título de uma seção do relatório.
section() { printf '\n=== %s ===\n' "$*"; }
# Executa uma consulta de diagnóstico quando o comando está disponível.
read_cmd() {
  "$@" 2>/dev/null || printf '[indisponivel ou acesso insuficiente]\n'
}
# Lista entradas de início automático sem executar seus comandos.
autostart() {
  local dir file name report
  local -a dirs
  local -A seen=()
  # Lê o valor/registro sem interpretar escapes de barra invertida.
  IFS=: read -r -a dirs <<< "${XDG_CONFIG_DIRS:-/etc/xdg}"
  # Percorre os itens disponíveis, usando dir como o elemento corrente de cada iteração.
  for dir in "${XDG_CONFIG_HOME:-$HOME/.config}" "${dirs[@]}"; do
    # Percorre os itens disponíveis, usando file como o elemento corrente de cada iteração.
    for file in "$dir"/autostart/*.desktop; do
      [[ -f "$file" && -r "$file" ]] || continue
      name="${file##*/}"
      [[ ! "${seen[$name]+x}" ]] || continue
      seen[$name]=1
      # Nao leia Exec: argumentos de programas podem conter dados privados.
      report="$(awk '/^\[Desktop Entry\]/{entry=1;next} /^\[/{entry=0} entry && /^(Hidden|X-GNOME-Autostart-enabled|OnlyShowIn|NotShowIn)=/{printf "%s ",$0}' "$file")"
      printf '%s\t%s\n' "$name" "${report:-sem bloqueio explicito}"
    done
  done
}
# Calcula os serviços opcionais candidatos à otimização.
candidates() {
  local group unit units
  # Percorre os itens disponíveis, usando group como o elemento corrente de cada iteração.
  for group in "${groups[@]}"; do
    units="$(enabled_units "$group")"
    [[ -n "$units" ]] || continue
    printf '\n[%s] %s\n' "$group" "$(group_reason "$group")"
    # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
    while IFS= read -r unit; do
      printf '  %s (enabled)\n' "$unit"
      # Consulta ou altera somente a unidade systemd explicitamente indicada.
      systemctl show "$unit" -p ActiveState -p MemoryCurrent -p TriggeredBy 2>/dev/null || true
    done <<< "$units"
  done
}
# Coleta dados de memória, processos, boot e unidades sem alterar o sistema.
diagnose() {
  section 'Tempo ligado e RAM'
  read_cmd uptime
  read_cmd free -h
  awk '/^(MemTotal|MemAvailable|Cached|SReclaimable|SwapTotal|SwapFree):/{print}' /proc/meminfo
  echo 'Compare MemAvailable apos login e repouso; cache recuperavel nao e RAM perdida.'
  section 'Top processos por RSS (KiB; memoria compartilhada pode ser contada mais de uma vez)'
  ps -eo pid,comm,rss,%mem --sort=-rss | awk 'NR<=26'
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v smem >/dev/null; then
    section 'Top processos por PSS (KiB, apenas processos acessiveis ao usuario)'
    smem -c 'pid name pss rss' -s pss -r 2>/dev/null | awk 'NR<=26' || true
  fi
  section 'Aplicativos XDG autostart (inventario, nao prova de execucao)'
  autostart
  if available_systemd; then
    section 'Servicos de sistema em execucao'
    read_cmd systemctl list-units --type=service --state=running --no-pager --no-legend
    section 'Servicos de sistema habilitados no boot'
    read_cmd systemctl list-unit-files --type=service --state=enabled --no-pager --no-legend
    section 'Servico por usuario: execucao e habilitacao'
    read_cmd systemctl --user list-units --type=service --state=running --no-pager --no-legend
    read_cmd systemctl --user list-unit-files --type=service --state=enabled --no-pager --no-legend
    section 'Timers do sistema / usuario'
    read_cmd systemctl list-timers --all --no-pager
    read_cmd systemctl --user list-timers --all --no-pager
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
    if command -v systemd-cgtop >/dev/null; then
      section 'Consumo por cgroup (amostra instantanea, grupos hierarquicos nao somar)'
      systemd-cgtop --batch --iterations=1 --depth=3 --order=memory 2>/dev/null | awk 'NR<=35' || true
    fi
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
    if command -v systemd-analyze >/dev/null; then
      section 'Tempo de boot (nao mede RAM)'
      read_cmd systemd-analyze time
      systemd-analyze blame --no-pager 2>/dev/null | awk 'NR<=25' || true
    fi
    section 'Candidatos a revisar (nao sao automaticamente desnecessarios)'
    candidates
    echo 'Revise tambem Docker Desktop, libvirt/QEMU, containerd, IDEs e apps de login se aparecerem; este script nao os desativa automaticamente.'
  else
    echo 'Gerenciador systemd indisponivel; diagnostico de unidades nao executado.'
  fi
}
# Revisa, confirma e desabilita apenas unidades opcionais com registro para restauração.
optimize() {
  local choice answer backup unit
  local -a units
  available_systemd || { echo 'systemd indisponivel.' >&2; return 1; }
  diagnose
  [[ "${1:-}" != --dry-run ]] || { echo 'SIMULACAO: nenhuma unidade alterada.'; return 0; }
  [[ "$EUID" != 0 && -t 0 ]] || { echo 'Execute como usuario normal em terminal interativo; sem sudo no script.' >&2; return 1; }
  echo 'Selecione um grupo somente se NAO usa a funcionalidade. Nada e parado agora; mudanca para proximos boots.'
  # Lê o valor/registro sem interpretar escapes de barra invertida.
  read -r -p 'Grupo (docker/impressao/descoberta/bluetooth; vazio cancela): ' choice
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -n "$choice" ]] || return 0
  group_units "$choice" >/dev/null || { echo 'Grupo invalido.' >&2; return 1; }
  # Carrega a saída da consulta em array para preservar um item por linha.
  mapfile -t units < <(enabled_units "$choice")
  (("${#units[@]}")) || { echo 'Nenhuma unidade habilitada neste grupo.'; return 0; }
  printf '%s\n' "$(group_reason "$choice")" "${units[@]}"
  echo 'Dependencias ou ativacao D-Bus podem iniciar novamente uma unidade. Nao sera feito mask.'
  # Lê o valor/registro sem interpretar escapes de barra invertida.
  read -r -p 'Digite DESATIVAR para confirmar: ' answer
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$answer" == DESATIVAR ]] || return 0
  # Confirme sudo primeiro, salve estado antes da operacao; sem --now/stop.
  sudo -v || return 1
  [[ "$(enabled_units "$choice")" == "$(printf '%s\n' "${units[@]}")" ]] || { echo "Estado mudou; revise novamente." >&2; return 1; }
  # Restringe as permissões padrão de arquivos de estado criados pelo processo.
  umask 077
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p -- "$state"
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  backup="$(mktemp "$state/boot-$choice-XXXXXXXX.state")"
  printf '%s\n' "$choice" "${units[@]}" > "$backup"
  printf 'Backup: %s\n' "$backup"
  # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
  # ocorreu.
  if ! sudo systemctl disable "${units[@]}"; then
    echo 'Falha ou alteracao parcial; use restaurar com o backup acima.' >&2
    return 1
  fi
  # Percorre os itens disponíveis, usando unit como o elemento corrente de cada iteração.
  for unit in "${units[@]}"; do
    printf '%s: %s\n' "$unit" "$(systemctl is-enabled "$unit" 2>/dev/null || true)"
  done
  printf 'Reverter: bash %q restaurar %q\n' "${BASH_SOURCE[0]}" "$backup"
  echo 'Reinicie quando conveniente e compare --diagnose-ram em condicoes iguais.'
}
# Reabilita somente as unidades registradas no backup, sem iniciá-las imediatamente.
restore() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local backup="$1" group unit
  local -a saved valid=()
  [[ "$EUID" != 0 && -t 0 ]] || { echo 'Execute em terminal de usuario normal.' >&2; return 1; }
  [[ -f "$backup" && ! -L "$backup" ]] || { echo 'Backup invalido.' >&2; return 1; }
  # Carrega a saída da consulta em array para preservar um item por linha.
  mapfile -t saved < "$backup"
  (("${#saved[@]}" >= 2)) || return 1
  group="${saved[0]}"
  group_units "$group" >/dev/null || return 1
  # Percorre os itens disponíveis, usando unit como o elemento corrente de cada iteração.
  for unit in "${saved[@]:1}"; do
    group_units "$group" | grep -Fxq -- "$unit" || { echo 'Unidade fora do grupo permitido.' >&2; return 1; }
    valid+=("$unit")
  done
  available_systemd || return 1
  # Consulta ou altera somente a unidade systemd explicitamente indicada.
  sudo systemctl enable "${valid[@]}"
  echo 'Configuracao de boot restaurada (sem iniciar unidades agora).'
}
# Seleciona a implementação aplicável ao valor de "$mode"; os demais casos seguem os seus próprios
# caminhos.
case "$mode" in
  diagnosticar) (($#==0)) || exit 2; diagnose ;;
  otimizar) [[ $# == 0 || ( $# == 1 && "$1" == --dry-run ) ]] || exit 2; optimize "$@" ;;
  restaurar) (($#==1)) || exit 2; restore "$1" ;;
  *) echo 'Uso: bash scripts/diagnostico-ram.sh [diagnosticar|otimizar [--dry-run]|restaurar BACKUP]' >&2; exit 2 ;;
esac
