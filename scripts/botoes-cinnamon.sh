#!/usr/bin/env bash
# Valida a sessão Cinnamon, argumentos e dependências antes de executar o código Python de
# botões/GTK.
# Repair ordinary Muffin decorations and GTK client-side decorations.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$ROOT/lib/platform.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$ROOT/lib/core.sh"
mode="${1:---dry-run}"
# Seleciona a implementação aplicável ao valor de "$mode"; os demais casos seguem os seus próprios
# caminhos.
case "$mode" in
  --apply|--verify|--dry-run) (($# <= 1)) || die "Argumentos extras."; shift || true ;;
  --restore) (($# == 2)) || die "Informe o caminho do backup."; shift ;;
  -h|--help) printf '%s\n' 'Uso: bash scripts/botoes-cinnamon.sh --apply|--verify|--dry-run|--restore BACKUP'; exit 0 ;;
  *) die "Modo invalido." ;;
esac
if [[ "$mode" != --dry-run ]]; then
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$EUID" != 0 ]] || die "Execute como usuario normal."
  cinnamon_session_ok || die "Abra um terminal na sessao Cinnamon X11."
fi
# Cinnamon's native Python provides PyGObject; avoid a virtualenv shadowing it.
py=/usr/bin/python3
[[ -x "$py" ]] || py="$(command -v python3)"
"$py" -c 'from gi.repository import Gio, GLib' || die "PyGObject indisponivel no Python do sistema."
args=(--dark)
# Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
if detect_platform /etc/os-release && [[ "$DISTRO_BACKEND" == lmde && "$DISTRO_VERSION" =~ ^7(\.|$) ]]; then
  args+=(--gtk4-contrast)
fi
# Seleciona a implementação aplicável ao valor de "$mode"; os demais casos seguem os seus próprios
# caminhos.
case "$mode" in
  --dry-run) exec "$py" "$ROOT/scripts/botoes-cinnamon.py" plan "${args[@]}" ;;
  --apply) exec "$py" "$ROOT/scripts/botoes-cinnamon.py" apply "${args[@]}" ;;
  --verify) exec "$py" "$ROOT/scripts/botoes-cinnamon.py" verify "${args[@]}" ;;
  --restore) exec "$py" "$ROOT/scripts/botoes-cinnamon.py" restore "$1" ;;
esac
