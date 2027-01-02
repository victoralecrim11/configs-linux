#!/usr/bin/env bash
# Real Zsh in temporary HOME; installers and package manager never run.
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
export HOME="$TMP/home with space" XDG_CONFIG_HOME="$TMP/xdg config" XDG_DATA_HOME="$TMP/xdg data"
export XDG_STATE_HOME="$TMP/state" XDG_CURRENT_DESKTOP=Cinnamon
unset ZDOTDIR NVM_DIR MISE_DATA_DIR
mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
source "$ROOT/lib/zsh.sh"
source "$ROOT/lib/profile-policy.sh"
source "$ROOT/lib/dev.sh"
source "$ROOT/lib/only-tools.sh"
info() { :; }
warn() { :; }
fixture="$ROOT/tests/fixtures/lmde-7.os-release"
for fixture in "$ROOT"/tests/fixtures/*.os-release; do
  [[ "$fixture" != *unknown* ]] || continue
  out="$(bash "$ROOT/install.sh" --zsh-only --dry-run --os-release "$fixture")"
  grep -Fq 'Modo isolado: zsh (module: Zsh nativo e PATH' <<< "$out"
  ! grep -q 'Perfil: dev-fullstack' <<< "$out"
  out="$(bash "$ROOT/install.sh" --dry-run --os-release "$fixture")"
  grep -Fq 'Zsh nativo com PATH de desenvolvimento' <<< "$out"
  grep -Eq 'Catalogo Developer:.*\bzsh\b' <<< "$out"
done
out="$(bash "$ROOT/install.sh" --ai-only --zsh-only --dry-run --os-release "$ROOT/tests/fixtures/lmde-7.os-release")"
grep -Fq 'Ferramentas selecionadas (2): ai zsh' <<< "$out"
[[ ! -e "$HOME/.zshrc" && ! -e "$XDG_STATE_HOME" ]]
! developer_packages none | grep -Fxq zsh
developer_packages zsh | grep -Fxq zsh

# Existing file, preserve content and mode, one backup and idempotent rerun.
export ZDOTDIR="$TMP/custom zsh"
mkdir -p "$ZDOTDIR"
rc="$ZDOTDIR/.zshrc"
printf '# user customization\nexport CUSTOM_ZSH_TEST=preserved\npath=("$HOME/a custom bin" $path)\n' > "$rc"
chmod 640 "$rc"
cp -p "$rc" "$TMP/old"
setup_zsh_config
zsh_configured
[[ "$(stat -c '%a' "$rc")" == 640 ]]
mapfile -t backups < <(find "$ZDOTDIR" -maxdepth 1 -name '.zshrc.bak-configs-linux.*')
[[ ${#backups[@]} == 1 ]]
cmp -s "$TMP/old" "${backups[0]}"
cp "$rc" "$TMP/first"
setup_zsh_config
cmp -s "$TMP/first" "$rc"
[[ "$(find "$ZDOTDIR" -maxdepth 1 -name '.zshrc.bak-configs-linux.*' | wc -l)" == 1 ]]

# Fake real-world toolchain layouts (no npm/SDK installation or network).
mkdir -p "$HOME/.local/bin" "$HOME/.dotnet" "$XDG_CONFIG_HOME/nvm/versions/node/v26.mock/bin" "$XDG_DATA_HOME/mise/shims"
cat > "$HOME/.local/bin/mise" <<'MOCK'
#!/usr/bin/env bash
[[ "$*" == 'activate zsh' ]] || exit 1
printf 'export MISE_TEST_ACTIVATED=1\nmise() { :; }\n'
MOCK
cat > "$XDG_CONFIG_HOME/nvm/nvm.sh" <<'MOCK'
nvm() {
    if [[ "$*" == 'use --silent default' ]]; then
        path=("$NVM_DIR/versions/node/v26.mock/bin" "${path[@]}")
    else return 1; fi
}
MOCK
for bin in node npm openclaude codex gemini opencode; do
  printf '#!/bin/sh\nprintf "mock %s\\n"\n' "$bin" > "$XDG_CONFIG_HOME/nvm/versions/node/v26.mock/bin/$bin"
  chmod +x "$XDG_CONFIG_HOME/nvm/versions/node/v26.mock/bin/$bin"
done
printf '#!/bin/sh\nexit 0\n' > "$HOME/.dotnet/dotnet"
chmod +x "$HOME/.local/bin/mise" "$HOME/.dotnet/dotnet"
env PATH=/usr/bin:/bin zsh -ic '
  [[ $CUSTOM_ZSH_TEST == preserved && $MISE_TEST_ACTIVATED == 1 ]] || exit 1
  for tool in node npm openclaude codex gemini opencode; do
    [[ $(command -v "$tool") == "$NVM_DIR/versions/node/v26.mock/bin/$tool" ]] || exit 2
  done
  [[ $(command -v dotnet) == "$HOME/.dotnet/dotnet" ]] || exit 3
  print -rl -- "${path[@]}" | grep -Fxq "$HOME/a custom bin" || exit 4
  print -rl -- "${path[@]}" | grep -Fxq "$XDG_DATA_HOME/flatpak/exports/bin" || exit 5
  print -rl -- "${path[@]}" | grep -Fxq "$XDG_DATA_HOME/mise/shims" || exit 6
  [[ -z $(print -l -- $path | sort | uniq -d) ]] || exit 7
  openclaude --version
'
# Refresh a managed block in place while preserving content before/after.
printf '\nexport AFTER_MANAGED=preserved\n' >> "$rc"
sed -i 's/# PATH de desenvolvimento; NVM e Mise resolvem as versoes dinamicamente./# old managed comment/' "$rc"
! zsh_configured
setup_zsh_config
zsh_configured
grep -Fxq 'export CUSTOM_ZSH_TEST=preserved' "$rc"
grep -Fxq 'export AFTER_MANAGED=preserved' "$rc"
[[ "$(tail -n1 "$rc")" == 'export AFTER_MANAGED=preserved' ]]
# Refuse malformed markers, symlinks, and invalid syntax.
printf '\n# >>> configs-linux: zsh-path >>>\n' >> "$rc"
cp "$rc" "$TMP/conflict"
! setup_zsh_config
cmp -s "$TMP/conflict" "$rc"
rm "$rc"
ln -s "$TMP/old" "$rc"
! setup_zsh_config
[[ -L "$rc" ]]
rm "$rc"
printf 'if then\n' > "$rc"
cp "$rc" "$TMP/invalid"
! setup_zsh_config
cmp -s "$TMP/invalid" "$rc"
# Only-run dispatch installs the package and configuration, not runtimes/profile.
unset ZDOTDIR
calls="$TMP/calls"
: > "$calls"
only_native() { printf '%s\n' "$*" >> "$calls"; }
only_run zsh
zsh_configured
[[ "$(cat "$calls")" == zsh ]]
[[ ! -e "$HOME/.bashrc" && ! -e "$XDG_STATE_HOME" ]]
printf '[OK] Zsh: multidistro, PATH real, NVM/Mise, XDG/ZDOTDIR, backup, idempotencia e conflitos\n'
