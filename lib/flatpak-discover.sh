#!/usr/bin/env bash
# Integra Flatpak/Flathub à loja correta do desktop; Whatsie é um extra sem login ou autostart
# automático.
# Integracao idempotente do Flatpak/Flathub com a loja da distro.
# O remoto e configurado para o usuario atual, sem sudo e sem alterar remotos existentes.
# Procura Flathub nos escopos usuário e sistema para não duplicar o remoto.
flatpak_flathub_exists() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local scope="$1"
  flatpak remotes "$scope" --columns=name 2>/dev/null | grep -Fxq flathub
}
# Configura somente o motor Flatpak e o remoto; nao instala uma loja grafica.
# Usado tambem pelos modos isolados. Nao duplica o remoto nem sobrescreve configuracoes.
flatpak_ensure_flathub() {
  if ! command -v flatpak >/dev/null; then
    (package_install_optional "Motor Flatpak" flatpak) || return 1
  fi
  command -v flatpak >/dev/null || { warn "Flatpak indisponivel."; return 1; }
  if flatpak_flathub_exists --user || flatpak_flathub_exists --system; then
    return 0
  fi
  info "Adicionando Flathub para o usuario atual."
  flatpak remote-add --user --if-not-exists flathub \
    https://dl.flathub.org/repo/flathub.flatpakrepo || return 1
  flatpak_flathub_exists --user
}

# Confere o ID exato em ambos os escopos, sem depender de executaveis do host.
flatpak_app_installed() {
  command -v flatpak >/dev/null 2>&1 &&
    { flatpak info --user "$1" >/dev/null 2>&1 ||
      flatpak info --system "$1" >/dev/null 2>&1; }
}

# Mesma politica de escopo para todos os apps: usuario se disponivel, senao sistema.
# Nao inicia apps, altera permissoes, usa fallback nativo ou instala runtimes manualmente.
flatpak_install_app() {
  local id="$1"
  if flatpak_app_installed "$id"; then info "Flatpak ja instalado: $id"; return 0; fi
  flatpak_ensure_flathub || { warn "Flathub indisponivel: $id"; return 1; }
  if flatpak_flathub_exists --user; then
    flatpak install --user -y flathub "$id" || return 1
  else
    sudo flatpak install --system -y flathub "$id" || return 1
  fi
  flatpak_app_installed "$id" || { warn "Flatpak ausente apos instalacao: $id"; return 1; }
}

# Inventario dos novos extras Flatpak, separado dos registros historicos nativos.
profile_flatpak_ids() {
  local extras="$1"
  if profile_has "$extras" chrome-flatpak; then echo com.google.Chrome; fi
  if profile_has "$extras" edge-flatpak; then echo com.microsoft.Edge; fi
  if profile_has "$extras" firefox-flatpak; then echo org.mozilla.firefox; fi
  if profile_has "$extras" vscode-flatpak; then echo com.visualstudio.code; fi
  if profile_has "$extras" dbeaver; then echo io.dbeaver.DBeaverCommunity; fi
  if profile_has "$extras" onlyoffice; then echo org.onlyoffice.desktopeditors; fi
  if [[ "${DESKTOP_KIND:-other}" != other ]] && profile_has "$extras" system-tools-flatpak; then
    echo io.github.thetumultuousunicornofdarkness.cpu-x
  fi
  return 0
}

# Mapeia os pacotes da loja Flatpak ao desktop e família da distro.
flatpak_store_packages() {
  printf '%s\n' flatpak
  # Seleciona a implementação aplicável ao valor de "${DESKTOP_KIND:-other}"; os demais casos seguem
  # os seus próprios caminhos.
  case "${DESKTOP_KIND:-other}" in
    other) return 0 ;;
  esac
  # Seleciona a implementação aplicável ao valor de "${DISTRO_BACKEND:-}"; os demais casos seguem os
  # seus próprios caminhos.
  case "${DISTRO_BACKEND:-}" in
    mint|lmde) printf '%s\n' mintinstall; return ;;
    cachyos) printf '%s\n' cachyos-packageinstaller; return ;;
  esac
  # Seleciona a implementação aplicável ao valor de "${DESKTOP_KIND:-other}"; os demais casos seguem
  # os seus próprios caminhos.
  case "${DESKTOP_KIND:-other}" in
    kde) printf '%s\n' plasma-discover plasma-discover-backend-flatpak kde-config-flatpak ;;
    gnome) printf '%s\n' gnome-software ;;
    *) ;; # Nao instalar outra interface grafica para obter uma loja.
  esac
}
# Instala a integração gráfica compatível e adiciona Flathub somente quando necessário.
setup_flatpak_discover() {
  local pkg store="Flatpak"
  local -a packages
  # Carrega a saída da consulta em array para preservar um item por linha.
  mapfile -t packages < <(flatpak_store_packages)
  # Seleciona a implementação aplicável ao valor de "${packages[1]:-}"; os demais casos seguem os
  # seus próprios caminhos.
  case "${packages[1]:-}" in
    mintinstall) store="Gerenciador de Aplicativos do Mint" ;;
    cachyos-packageinstaller) store="CachyOS Package Installer" ;;
    plasma-discover) store=Discover ;;
    gnome-software) store="GNOME Software" ;;
  esac
  package_install_optional "Flatpak e $store" "${packages[@]}"
  # Percorre os itens disponíveis, usando pkg como o elemento corrente de cada iteração.
  for pkg in "${packages[@]}"; do
    has_package "$pkg" || warn "Integracao Flatpak incompleta: pacote ausente: $pkg"
  done
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if ! command -v flatpak >/dev/null; then warn "Flatpak indisponivel; Flathub nao configurado."; return 0; fi
  flatpak_ensure_flathub || die "Nao foi possivel configurar Flathub."
  info "Flatpak e Flathub configurados. Reabra $store; faca logout/login se necessario."
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "${DISTRO_BACKEND:-}" == cachyos ]]; then
    info "Package Installer: atualize para uma versao com suporte Flatpak e habilite a opcao nas configuracoes, se necessario."
    info "A disponibilidade da aba Flatpak nao foi verificada automaticamente."
  fi
}

# Cliente de WhatsApp Web de terceiros; somente instalar, nunca iniciar ou
# configurar autostart/sessao. Reutiliza o remoto existente (usuario ou sistema).
# Verifica o aplicativo Whatsie pelo identificador Flatpak.
whatsie_installed() {
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v flatpak >/dev/null 2>&1 &&
    { flatpak info --user com.ktechpit.whatsie >/dev/null 2>&1 ||
      flatpak info --system com.ktechpit.whatsie >/dev/null 2>&1; }
}
# Instala Whatsie quando solicitado sem configurar login nem início automático.
setup_whatsie() {
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "${DESKTOP_KIND:-other}" != other ]] || return 0
  if whatsie_installed; then info "Whatsie Flatpak ja instalado; preservado."; return 0; fi
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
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
