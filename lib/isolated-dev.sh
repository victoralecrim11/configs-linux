#!/usr/bin/env bash
# Install only managers, not toolchains; never use sudo for Mise.
mise_executable() {
  if command -v mise >/dev/null 2>&1; then command -v mise
  elif [[ -x "$HOME/.local/bin/mise" ]]; then printf '%s\n' "$HOME/.local/bin/mise"
  else return 1; fi
}
mise_installed() {
  local executable
  executable="$(mise_executable)" && "$executable" --version >/dev/null 2>&1
}
nix_executable() {
  local executable
  if command -v nix >/dev/null 2>&1; then command -v nix; return; fi
  for executable in "$HOME/.nix-profile/bin/nix" /nix/var/nix/profiles/default/bin/nix; do
    if [[ -x "$executable" ]]; then printf '%s\n' "$executable"; return 0; fi
  done
  return 1
}
nix_installed() {
  local executable
  executable="$(nix_executable)" && "$executable" --version >/dev/null 2>&1
}
download_manager_installer() {
  curl --proto '=https' --proto-redir '=https' --tlsv1.2 --fail --show-error --location --retry 2 "$1" -o "$2"
}
setup_mise() (
  if mise_installed; then info "Mise ja instalado; preservado."; return 0; fi
  # Do not overwrite an existing broken executable or symlink.
  if mise_executable >/dev/null || [[ -e "$HOME/.local/bin/mise" || -L "$HOME/.local/bin/mise" ]]; then
    warn "Mise existente nao funciona; repare-o manualmente."; return 1
  fi
  confirm "Instalar Mise oficial no HOME, sem instalar runtimes ou alterar o shell?" || return 1
  local tmp
  tmp="$(mktemp)" || return 1
  trap 'rm -f -- "$tmp"' EXIT
  download_manager_installer https://mise.run "$tmp" || return 1
  # The official installer verifies its release archive. No forced self-update.
  MISE_INSTALL_PATH="$HOME/.local/bin/mise" MISE_INSTALL_MODIFY_PATH=0 MISE_INSTALL_HELP=0 sh "$tmp" || return 1
  mise_installed || return 1
  info "Mise instalado. Use ~/.local/bin/mise exec <runtime>@<versao> -- <comando>."
)
nix_host_supported() {
  [[ "$(uname -m)" == x86_64 || "$(uname -m)" == aarch64 ]] &&
    [[ "$(ps -p 1 -o comm=)" == systemd ]] && command -v systemctl >/dev/null 2>&1
}
setup_nix() (
  if nix_installed; then info "Nix ja instalado; preservado."; return 0; fi
  if nix_executable >/dev/null || [[ -e /nix || -L /nix ]]; then
    warn "Nix anterior/incompleto detectado; nao reinstalamos nem removemos /nix."; return 1
  fi
  nix_host_supported || { warn "Nix requer Linux x86_64/aarch64 com systemd neste modo; use a documentacao oficial."; return 1; }
  confirm "Instalar Nix multiusuario oficial? Cria /nix, usuarios de build, configuracao de shell e daemon systemd." || return 1
  local tmp
  tmp="$(mktemp)" || return 1
  trap 'rm -f -- "$tmp"' EXIT
  download_manager_installer https://channels.nixos.org/nix-latest/nix-installer "$tmp" || return 1
  # Official multi-user setup (sandbox and systemd), never disable SELinux,
  # AppArmor or sandbox to work around a failed installation.
  local -a args=(install --enable-flakes)
  if (( ${PROFILE_AUTOMATIC:-0} || ${YES:-0} )); then args+=(--no-confirm); fi
  sh "$tmp" "${args[@]}" || return 1
  nix_installed || return 1
  info "Nix instalado. Abra novo terminal; use nix shell ou nix develop. Daemon gerenciado pelo Nix."
)
