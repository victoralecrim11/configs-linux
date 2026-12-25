#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/dev.sh"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
die() { echo "$*" >&2; exit 1; }
sudo() { "$@"; }
vscode_apt_source_text amd64 /usr/share/keyrings/vscode-microsoft.gpg > "$tmp/expected"
cp "$tmp/expected" "$tmp/source"
chmod 0600 "$tmp/source"
vscode_apt_source_repair "$tmp/source" "$tmp/expected"
[[ "$(stat -c %a "$tmp/source")" == 644 ]]
chmod 0600 "$tmp/source"
printf 'conteudo personalizado\n' >> "$tmp/source"
if (vscode_apt_source_repair "$tmp/source" "$tmp/expected") 2>/dev/null; then exit 1; fi
[[ "$(stat -c %a "$tmp/source")" == 600 ]]
ln -s "$tmp/expected" "$tmp/link"
if (vscode_apt_source_repair "$tmp/link" "$tmp/expected") 2>/dev/null; then exit 1; fi
grep -Fq 'sudo install -m 0644 "$tmp/vscode.sources" "$source_file"' "$ROOT/lib/dev.sh"
echo '[OK] VS Code: fonte publica 0644, repara somente conteudo esperado, rejeita symlink e customizacao'


# A downloaded and unpacked binary does not prove that APT completed the package.
package_family() { printf 'apt'; }
dev_ai_command_exists() { [[ "$1" == code ]]; }
dpkg-query() { printf '%s' "$FAKE_DPKG_STATUS"; }
FAKE_DPKG_STATUS='install ok half-configured'
if vscode_installed; then exit 1; fi
FAKE_DPKG_STATUS='install ok unpacked'
if vscode_installed; then exit 1; fi
FAKE_DPKG_STATUS='install ok installed'
vscode_installed
# Mock the privileged debconf call and verify exact scoped responses.
sudo() {
  [[ "$1" == debconf-set-selections ]] || return 1
  cat > "$tmp/selections"
}
vscode_debconf_prepare
grep -Fxq 'code code/add-microsoft-repo boolean false' "$tmp/selections"
grep -Fxq 'code code/add-copilot-command boolean false' "$tmp/selections"
echo '[OK] VS Code: pacote completo verificado e perguntas duplicadas evitadas'
