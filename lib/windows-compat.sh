#!/usr/bin/env bash
# Compatibilidade Windows opcional: ferramentas nativas e frontends isolados Flatpak.
# Não executa EXEs, não inicializa prefixos e não altera multilib, sandbox ou autostart.

windows_compat_supported() {
  [[ "${DESKTOP_KIND:-other}" != other && "$(uname -m)" == x86_64 ]]
}

windows_compat_packages() {
  printf '%s\n' wine winetricks
}

# IDs fixos do Flathub; a mesma lista orienta instalação e inventário.
windows_compat_flatpak_ids() {
  local extras="$1"
  if profile_has "$extras" windows-apps; then
    printf '%s\n' com.usebottles.bottles
  fi
  if profile_has "$extras" windows-games; then
    printf '%s\n' net.lutris.Lutris com.heroicgameslauncher.hgl
  fi
}

windows_compat_plan() {
  local extras="$1"
  if profile_has "$extras" windows-apps; then
    info "Windows apps: Wine e Winetricks (repositorios nativos), Bottles (com.usebottles.bottles, Flathub)."
    info "Nao habilita i386/multilib; suporte a EXEs 32-bit depende da distro/runner. Sem prefixos ou DLLs pre-instalados."
  fi
  if profile_has "$extras" windows-games; then
    info "Windows games: Lutris (net.lutris.Lutris) e Heroic (com.heroicgameslauncher.hgl), Flathub; runners e jogos sob demanda."
  fi
  return 0
}

windows_compat_flatpak_installed() {
  local id="$1"
  command -v flatpak >/dev/null 2>&1 &&
    { flatpak info --user "$id" >/dev/null 2>&1 ||
      flatpak info --system "$id" >/dev/null 2>&1; }
}

# Preserva instalações e o remoto existente. Não adiciona feeds nem overrides.
windows_compat_install_flatpak() {
  local id="$1"
  if windows_compat_flatpak_installed "$id"; then info "Ja instalado: $id"; return 0; fi
  if ! command -v flatpak >/dev/null; then warn "Flatpak indisponivel: $id"; return 1; fi
  if flatpak_flathub_exists --user; then
    flatpak install --user -y flathub "$id" || return 1
  elif flatpak_flathub_exists --system; then
    sudo flatpak install --system -y flathub "$id" || return 1
  else
    warn "Flathub indisponivel: $id"
    return 1
  fi
  windows_compat_flatpak_installed "$id"
}

setup_windows_compat() {
  local extras="$1" id pkg result=0
  local -a packages
  if ! windows_compat_supported; then warn "Compatibilidade Windows requer desktop x86_64."; return 1; fi
  if profile_has "$extras" windows-apps; then
    mapfile -t packages < <(windows_compat_packages)
    # Se Wine já veio das ferramentas de sistema, o backend preserva o pacote instalado.
    (package_install_optional "Compatibilidade Windows" "${packages[@]}") || result=1
    for pkg in "${packages[@]}"; do
      has_package "$pkg" || { warn "Compatibilidade Windows: pacote ausente: $pkg"; result=1; }
    done
    if [[ "$(package_family)" == apt ]] && ! dpkg --print-foreign-architectures | grep -Fxq i386; then
      info "Wine: i386 nao habilitada; use um runner compativel ou configure suporte 32-bit conscientemente."
    fi
  fi
  # Tenta os frontends independentemente de falhas de pacote ou de outro Flatpak.
  while IFS= read -r id; do
    windows_compat_install_flatpak "$id" || { warn "Flatpak ausente: $id"; result=1; }
  done < <(windows_compat_flatpak_ids "$extras")
  return "$result"
}
