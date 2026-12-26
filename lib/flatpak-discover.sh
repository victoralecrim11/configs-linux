#!/usr/bin/env bash
# Integracao idempotente do Flatpak/Flathub com a loja da distro.
# O remoto e configurado para o usuario atual, sem sudo e sem alterar remotos existentes.
flatpak_flathub_exists() {
  local scope="$1"
  flatpak remotes "$scope" --columns=name 2>/dev/null | grep -Fxq flathub
}
flatpak_store_packages() {
  printf '%s\n' flatpak
  case "${DESKTOP_KIND:-other}" in
    other) return 0 ;;
  esac
  case "${DISTRO_BACKEND:-}" in
    mint|lmde) printf '%s\n' mintinstall; return ;;
    cachyos) printf '%s\n' cachyos-packageinstaller; return ;;
  esac
  case "${DESKTOP_KIND:-other}" in
    kde) printf '%s\n' plasma-discover plasma-discover-backend-flatpak kde-config-flatpak ;;
    gnome) printf '%s\n' gnome-software ;;
    *) ;; # Nao instalar outra interface grafica para obter uma loja.
  esac
}
setup_flatpak_discover() {
  local pkg store="Flatpak"
  local -a packages
  mapfile -t packages < <(flatpak_store_packages)
  case "${packages[1]:-}" in
    mintinstall) store="Gerenciador de Aplicativos do Mint" ;;
    cachyos-packageinstaller) store="CachyOS Package Installer" ;;
    plasma-discover) store=Discover ;;
    gnome-software) store="GNOME Software" ;;
  esac
  package_install_optional "Flatpak e $store" "${packages[@]}"
  for pkg in "${packages[@]}"; do
    has_package "$pkg" || warn "Integracao Flatpak incompleta: pacote ausente: $pkg"
  done
  if ! command -v flatpak >/dev/null; then warn "Flatpak indisponivel; Flathub nao configurado."; return 0; fi
  if flatpak_flathub_exists --user; then
    info "Flathub ja configurado para este usuario; preservado."
  elif flatpak_flathub_exists --system; then
    info "Flathub ja configurado no sistema; preservado, sem duplicar remoto."
  else
    info "Adicionando Flathub para o usuario atual."
    flatpak remote-add --user --if-not-exists flathub \
      https://dl.flathub.org/repo/flathub.flatpakrepo ||
      die "Nao foi possivel adicionar Flathub ao Flatpak do usuario."
    flatpak_flathub_exists --user ||
      die "Flathub nao apareceu na lista de remotos do usuario apos a configuracao."
  fi
  info "Flatpak e Flathub configurados. Reabra $store; faca logout/login se necessario."
  if [[ "${DISTRO_BACKEND:-}" == cachyos ]]; then
    info "Package Installer: atualize para uma versao com suporte Flatpak e habilite a opcao nas configuracoes, se necessario."
    info "A disponibilidade da aba Flatpak nao foi verificada automaticamente."
  fi
}

# Cliente de WhatsApp Web de terceiros; somente instalar, nunca iniciar ou
# configurar autostart/sessao. Reutiliza o remoto existente (usuario ou sistema).
whatsie_installed() {
  command -v flatpak >/dev/null 2>&1 &&
    { flatpak info --user com.ktechpit.whatsie >/dev/null 2>&1 ||
      flatpak info --system com.ktechpit.whatsie >/dev/null 2>&1; }
}
setup_whatsie() {
  [[ "${DESKTOP_KIND:-other}" != other ]] || return 0
  if whatsie_installed; then info "Whatsie Flatpak ja instalado; preservado."; return 0; fi
  if ! command -v flatpak >/dev/null; then
    warn "Whatsie indisponivel: Flatpak nao instalado."
    return 1
  fi
  if flatpak_flathub_exists --user; then
    flatpak install --user -y flathub com.ktechpit.whatsie || return 1
  elif flatpak_flathub_exists --system; then
    sudo flatpak install --system -y flathub com.ktechpit.whatsie || return 1
  else
    warn "Whatsie indisponivel: remoto Flathub nao configurado."
    return 1
  fi
  whatsie_installed || { warn "Whatsie nao encontrado apos instalacao."; return 1; }
  info "Whatsie instalado; abra pelo menu quando desejar vincular seu WhatsApp."
}
