#!/usr/bin/env bash
# Installed as desktop-commander-local and desktop-commander-remote.
# Resolve NVM from a desktop launcher even when the login shell has no Node on PATH.
set -eo pipefail
export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
  source "$NVM_DIR/nvm.sh" --no-use
  nvm use default >/dev/null
fi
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
case "${0##*/}" in
  desktop-commander-remote) exec "$commander" remote "$@" ;;
  desktop-commander-local) exec "$commander" "$@" ;;
  *) echo "Use desktop-commander-local ou desktop-commander-remote." >&2; exit 2 ;;
esac
