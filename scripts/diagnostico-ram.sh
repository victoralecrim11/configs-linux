#!/usr/bin/env bash
# Diagnostico somente leitura por padrao; otimizacao explicita, reversivel, sem parar processos.
set -Eeuo pipefail
export LC_ALL=C
mode="${1:-diagnosticar}"
if (($#)); then shift; fi
state="${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/ram"
# Grupos fechados, intencionalmente sem rede, sessao, audio, atualizacoes,
# seguranca, energia, armazenamento, login, CopyQ ou gestos.
groups=(docker impressao descoberta bluetooth)
group_units() {
  case "$1" in
    docker) printf '%s\n' docker.service docker.socket ;;
    impressao) printf '%s\n' cups.service cups.socket cups.path cups-browsed.service ;;
    descoberta) printf '%s\n' avahi-daemon.service avahi-daemon.socket ;;
    bluetooth) printf '%s\n' bluetooth.service ;;
    *) return 1 ;;
  esac
}
group_reason() {
  case "$1" in
    docker) echo 'Docker Engine: containers com reinicio automatico nao iniciarao no boot; containerd preservado.' ;;
    impressao) echo 'CUPS: impressoras locais/em rede e descoberta de impressoras podem deixar de funcionar.' ;;
    descoberta) echo 'Avahi: descoberta mDNS/Bonjour, nomes .local e dispositivos de rede podem deixar de funcionar.' ;;
    bluetooth) echo 'Bluetooth: fones, mouse, teclado e outros dispositivos podem deixar de conectar.' ;;
  esac
}
enabled_units() {
  local unit status
  while IFS= read -r unit; do
    status="$(systemctl is-enabled "$unit" 2>/dev/null || true)"
    # Somente enabled persistente: nao modifique static, alias, runtime ou masked.
    [[ "$status" == enabled ]] && printf '%s\n' "$unit"
  done < <(group_units "$1")
  return 0
}
available_systemd() {
  command -v systemctl >/dev/null && [[ "$(systemctl show -p Version --value 2>/dev/null)" != "" ]]
}
section() { printf '\n=== %s ===\n' "$*"; }
read_cmd() {
  "$@" 2>/dev/null || printf '[indisponivel ou acesso insuficiente]\n'
}
autostart() {
  local dir file name report
  local -a dirs
  local -A seen=()
  IFS=: read -r -a dirs <<< "${XDG_CONFIG_DIRS:-/etc/xdg}"
  for dir in "${XDG_CONFIG_HOME:-$HOME/.config}" "${dirs[@]}"; do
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
candidates() {
  local group unit units
  for group in "${groups[@]}"; do
    units="$(enabled_units "$group")"
    [[ -n "$units" ]] || continue
    printf '\n[%s] %s\n' "$group" "$(group_reason "$group")"
    while IFS= read -r unit; do
      printf '  %s (enabled)\n' "$unit"
      systemctl show "$unit" -p ActiveState -p MemoryCurrent -p TriggeredBy 2>/dev/null || true
    done <<< "$units"
  done
}
diagnose() {
  section 'Tempo ligado e RAM'
  read_cmd uptime
  read_cmd free -h
  awk '/^(MemTotal|MemAvailable|Cached|SReclaimable|SwapTotal|SwapFree):/{print}' /proc/meminfo
  echo 'Compare MemAvailable apos login e repouso; cache recuperavel nao e RAM perdida.'
  section 'Top processos por RSS (KiB; memoria compartilhada pode ser contada mais de uma vez)'
  ps -eo pid,comm,rss,%mem --sort=-rss | awk 'NR<=26'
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
    if command -v systemd-cgtop >/dev/null; then
      section 'Consumo por cgroup (amostra instantanea, grupos hierarquicos nao somar)'
      systemd-cgtop --batch --iterations=1 --depth=3 --order=memory 2>/dev/null | awk 'NR<=35' || true
    fi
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
optimize() {
  local choice answer backup unit
  local -a units
  available_systemd || { echo 'systemd indisponivel.' >&2; return 1; }
  diagnose
  [[ "${1:-}" != --dry-run ]] || { echo 'SIMULACAO: nenhuma unidade alterada.'; return 0; }
  [[ "$EUID" != 0 && -t 0 ]] || { echo 'Execute como usuario normal em terminal interativo; sem sudo no script.' >&2; return 1; }
  echo 'Selecione um grupo somente se NAO usa a funcionalidade. Nada e parado agora; mudanca para proximos boots.'
  read -r -p 'Grupo (docker/impressao/descoberta/bluetooth; vazio cancela): ' choice
  [[ -n "$choice" ]] || return 0
  group_units "$choice" >/dev/null || { echo 'Grupo invalido.' >&2; return 1; }
  mapfile -t units < <(enabled_units "$choice")
  (("${#units[@]}")) || { echo 'Nenhuma unidade habilitada neste grupo.'; return 0; }
  printf '%s\n' "$(group_reason "$choice")" "${units[@]}"
  echo 'Dependencias ou ativacao D-Bus podem iniciar novamente uma unidade. Nao sera feito mask.'
  read -r -p 'Digite DESATIVAR para confirmar: ' answer
  [[ "$answer" == DESATIVAR ]] || return 0
  # Confirme sudo primeiro, salve estado antes da operacao; sem --now/stop.
  sudo -v || return 1
  [[ "$(enabled_units "$choice")" == "$(printf '%s\n' "${units[@]}")" ]] || { echo "Estado mudou; revise novamente." >&2; return 1; }
  umask 077
  mkdir -p -- "$state"
  backup="$(mktemp "$state/boot-$choice-XXXXXXXX.state")"
  printf '%s\n' "$choice" "${units[@]}" > "$backup"
  printf 'Backup: %s\n' "$backup"
  if ! sudo systemctl disable "${units[@]}"; then
    echo 'Falha ou alteracao parcial; use restaurar com o backup acima.' >&2
    return 1
  fi
  for unit in "${units[@]}"; do
    printf '%s: %s\n' "$unit" "$(systemctl is-enabled "$unit" 2>/dev/null || true)"
  done
  printf 'Reverter: bash %q restaurar %q\n' "${BASH_SOURCE[0]}" "$backup"
  echo 'Reinicie quando conveniente e compare --diagnose-ram em condicoes iguais.'
}
restore() {
  local backup="$1" group unit
  local -a saved valid=()
  [[ "$EUID" != 0 && -t 0 ]] || { echo 'Execute em terminal de usuario normal.' >&2; return 1; }
  [[ -f "$backup" && ! -L "$backup" ]] || { echo 'Backup invalido.' >&2; return 1; }
  mapfile -t saved < "$backup"
  (("${#saved[@]}" >= 2)) || return 1
  group="${saved[0]}"
  group_units "$group" >/dev/null || return 1
  for unit in "${saved[@]:1}"; do
    group_units "$group" | grep -Fxq -- "$unit" || { echo 'Unidade fora do grupo permitido.' >&2; return 1; }
    valid+=("$unit")
  done
  available_systemd || return 1
  sudo systemctl enable "${valid[@]}"
  echo 'Configuracao de boot restaurada (sem iniciar unidades agora).'
}
case "$mode" in
  diagnosticar) (($#==0)) || exit 2; diagnose ;;
  otimizar) [[ $# == 0 || ( $# == 1 && "$1" == --dry-run ) ]] || exit 2; optimize "$@" ;;
  restaurar) (($#==1)) || exit 2; restore "$1" ;;
  *) echo 'Uso: bash scripts/diagnostico-ram.sh [diagnosticar|otimizar [--dry-run]|restaurar BACKUP]' >&2; exit 2 ;;
esac
