#!/usr/bin/env bash
# Resolve Node via NVM e despacha os modos local/remote do Desktop Commander sem iniciar pareamento
# automaticamente.
# Installed as desktop-commander-local and desktop-commander-remote.
# Resolve NVM from a desktop launcher even when the login shell has no Node on PATH.
set -eo pipefail
# Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
# Define o ambiente desta execução para localizar as ferramentas sem depender do shell de login.
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
# Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
  # Carrega funções/variáveis do módulo indicado no Bash desta execução.
  source "$NVM_DIR/nvm.sh" --no-use
  nvm use default >/dev/null
fi
# Confere se a dependência/componente já existe antes de escolher a próxima ação.
if ! command -v node >/dev/null || ! node -e 'const [a,b]=process.versions.node.split(".").map(Number); process.exit(a>22 || a===22 && b>=12 ? 0 : 1)'; then
  echo "Desktop Commander requer Node.js >=22.12. Atualize o Node padrao do NVM." >&2
  exit 1
fi
prefix="$(npm prefix -g)"
commander="$prefix/bin/desktop-commander"
if [[ ! -x "$commander" ]]; then
  echo "Desktop Commander nao encontrado; reaplique o perfil dev-fullstack." >&2
  exit 1
fi
# Seleciona a implementação aplicável ao valor de "${0##*/}"; os demais casos seguem os seus
# próprios caminhos.
case "${0##*/}" in
  desktop-commander-remote) exec "$commander" remote "$@" ;;
  desktop-commander-local) exec "$commander" "$@" ;;
  *) echo "Use desktop-commander-local ou desktop-commander-remote." >&2; exit 2 ;;
esac
