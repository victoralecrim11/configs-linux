#!/usr/bin/env bash
# Ponto de entrada auxiliar para executar apenas os ajustes visuais complementares do Full.
# Reaplica somente o visual do perfil Full, sem reinstalar aplicativos.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
[[ "$EUID" -ne 0 ]] || { echo "Execute sem sudo." >&2; exit 1; }
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$ROOT/lib/core.sh"
# Carrega funções/variáveis do módulo indicado no Bash desta execução.
source "$ROOT/lib/full-visual.sh"
setup_full_visual