#!/usr/bin/env bash
# PATH de desenvolvimento gerenciado no Zsh, sem alterar o shell de login.
# O bloco e literal: HOME, XDG e versoes de runtime sao resolvidos no novo shell.
zsh_path_block() {
  cat <<'ZSH'
# >>> configs-linux: zsh-path >>>
# PATH de desenvolvimento; NVM e Mise resolvem as versoes dinamicamente.
typeset -U path PATH
path=(
    "$HOME/.local/bin"
    "$HOME/.local/scripts"
    "$HOME/.dotnet/tools"
    "$HOME/.dotnet"
    "$HOME/.nix-profile/bin"
    "/nix/var/nix/profiles/default/bin"
    "${XDG_DATA_HOME:-$HOME/.local/share}/flatpak/exports/bin"
    "/var/lib/flatpak/exports/bin"
    "${path[@]}"
    "/usr/local/sbin"
    "/usr/local/bin"
    "/usr/sbin"
    "/usr/bin"
    "/sbin"
    "/bin"
    "${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims"
)
export PATH
# Reaproveita uma ativacao personalizada do Mise, se ja existir.
if (( ! $+functions[mise] && $+commands[mise] )); then
    if _configs_linux_mise="$(command mise activate zsh)"; then
        eval "$_configs_linux_mise"
    fi
    unset _configs_linux_mise
fi
# NVM vem depois de Mise para disponibilizar as CLIs npm do Node padrao.
if [[ -z ${NVM_DIR:-} ]]; then
    if [[ -s "${XDG_CONFIG_HOME:-$HOME/.config}/nvm/nvm.sh" ]]; then
        export NVM_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/nvm"
    else
        export NVM_DIR="$HOME/.nvm"
    fi
fi
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
    if (( ! $+functions[nvm] )); then
        source "$NVM_DIR/nvm.sh" --no-use
    fi
    if (( $+functions[nvm] )); then
        nvm use --silent default >/dev/null 2>&1 || true
    fi
fi
# <<< configs-linux: zsh-path <<<
ZSH
}

# Nao executa o zshrc para verificar a configuracao. Marcadores duplicados,
# invertidos ou sem fechamento sao tratados como conflito, nao sobrescritos.
zsh_rc_path() { printf '%s/.zshrc\n' "${ZDOTDIR:-$HOME}"; }
zsh_markers_valid() {
  awk '
    $0 == "# >>> configs-linux: zsh-path >>>" { if (inside || seen) bad=1; inside=1; seen=1 }
    $0 == "# <<< configs-linux: zsh-path <<<" { if (!inside) bad=1; inside=0 }
    END { exit (bad || inside) ? 1 : 0 }
  ' "$1"
}
zsh_configured() {
  local rc
  rc="$(zsh_rc_path)"
  command -v zsh >/dev/null 2>&1 && [[ -f "$rc" && ! -L "$rc" ]] &&
    zsh_markers_valid "$rc" &&
    cmp -s <(zsh_path_block) <(awk '
      $0 == "# >>> configs-linux: zsh-path >>>" { inside=1 }
      inside { print }
      $0 == "# <<< configs-linux: zsh-path <<<" { inside=0 }
    ' "$rc") && zsh -fn "$rc" >/dev/null 2>&1
}

# Preserva todo o restante do arquivo e sua permissao. Atualiza somente o bloco
# gerenciado; o primeiro uso acrescenta o bloco apos as configuracoes existentes.
setup_zsh_config() (
  local rc dir tmp block backup="" existed=0
  command -v zsh >/dev/null 2>&1 || { warn "Zsh indisponivel; PATH nao configurado."; return 1; }
  rc="$(zsh_rc_path)"; dir="${rc%/*}"
  if [[ -e "$rc" || -L "$rc" ]]; then
    [[ -f "$rc" && ! -L "$rc" ]] || { warn "Zshrc nao e arquivo regular; preservado: $rc"; return 1; }
    zsh_markers_valid "$rc" || { warn "Marcadores Zsh conflitantes; preservado: $rc"; return 1; }
    if zsh_configured; then info "PATH do Zsh ja configurado; preservado."; return 0; fi
    existed=1
  fi
  mkdir -p -- "$dir" || return 1
  tmp="$(mktemp "$dir/.configs-linux-zshrc.XXXXXXXX")" || return 1
  block="$(mktemp "$dir/.configs-linux-zsh-block.XXXXXXXX")" || { rm -f -- "$tmp"; return 1; }
  trap 'rm -f -- "$tmp" "$block"' EXIT
  zsh_path_block > "$block" || return 1
  if (( existed )); then
    backup="$(mktemp "$rc.bak-configs-linux.XXXXXXXX")" || return 1
    cp -p -- "$rc" "$backup" || { rm -f -- "$backup"; return 1; }
    zsh_markers_valid "$backup" || { warn "Marcadores Zsh conflitantes; preservado: $rc"; return 1; }
    chmod --reference="$backup" "$tmp" || return 1
    # Insere a nova versao na posicao do bloco anterior, se presente.
    awk -v block="$block" '
      function emit( line) { while ((getline line < block)>0) print line; close(block) }
      $0 == "# >>> configs-linux: zsh-path >>>" { emit(); inside=1; seen=1; next }
      $0 == "# <<< configs-linux: zsh-path <<<" { inside=0; next }
      !inside { print }
      END { if (!seen) { print ""; emit() } }
    ' "$backup" > "$tmp" || return 1
  else
    cat "$block" > "$tmp" || return 1
  fi
  if ! zsh -fn "$tmp"; then warn "Sintaxe Zsh invalida; arquivo original preservado."; return 1; fi
  if (( existed )); then
    [[ -f "$rc" && ! -L "$rc" ]] && cmp -s "$rc" "$backup" || { warn "Zshrc mudou durante a configuracao; preservado."; return 1; }
  else
    [[ ! -e "$rc" && ! -L "$rc" ]] || { warn "Zshrc apareceu durante a configuracao; preservado."; return 1; }
  fi
  mv -f -- "$tmp" "$rc" || return 1
  [[ -z "$backup" ]] || info "Backup Zsh: $backup"
  info "PATH do Zsh configurado. Abra um novo Zsh ou execute source ~/.zshrc (respeite ZDOTDIR)."
  zsh_configured
)
