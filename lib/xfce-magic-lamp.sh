#!/usr/bin/env bash
# Modo isolado: nao altera perfis Premium/Full nem usa autostart extra.
xfce_magic_lamp_session_ok() {
  [[ "$DISTRO_BACKEND" == mint && "$DESKTOP_KIND" == xfce &&
     "${XDG_SESSION_TYPE:-}" == x11 && -n "${DISPLAY:-}" &&
     -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]
}
xfce_magic_lamp_packages() {
  printf '%s\n' compiz compiz-plugins-default compiz-plugins compiz-gnome compizconfig-settings-manager python3-gi
}
xfce_magic_lamp_run() {
  local action="$1" pkg
  local -a packages
  xfce_magic_lamp_session_ok || die "Magic Lamp XFCE exige Linux Mint (base Ubuntu), XFCE X11 e terminal da sessao grafica."
  if (( DRY_RUN )); then
    case "$action" in
      on) info "SIMULACAO: instalar Compiz e configurar Magic Lamp no perfil Mint (350 ms). Pacotes: $(xfce_magic_lamp_packages | paste -sd ' ' -). Selecionar Compiz somente no proximo login; sem alterar a sessao atual." ;;
      off) info "SIMULACAO: restaurar backup do Magic Lamp e gerenciador anterior, sem remover pacotes." ;;
      status) info "SIMULACAO: consultar selecao do WM e backup, sem alteracoes." ;;
    esac
    return 0
  fi
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  if [[ "$action" == on ]]; then
    [[ "${COMPIZ_CONFIG_PROFILE:-}" == mint ]] || die "Perfil Compiz Mint nao confirmado; abra o terminal do XFCE apos login."
    command -v window-manager-launcher >/dev/null || die "Integracao mintdesktop indisponivel."
    require_cmd sudo
    require_cmd apt-cache
    require_cmd apt-get
    require_cmd dpkg-query
    mapfile -t packages < <(xfce_magic_lamp_packages)
    sudo -v || die "Autenticacao administrativa falhou."
    apt_update
    for pkg in "${packages[@]}"; do
      package_pick "$pkg" >/dev/null || die "Pacote indispensavel indisponivel: $pkg. Sem trocar WM."
    done
    apt_install_safe "Magic Lamp XFCE" "${packages[@]}"
    for pkg in "${packages[@]}"; do
      has_package "$pkg" || die "Pacote indispensavel ausente: $pkg. Sem trocar WM."
    done
    require_cmd compiz
    require_cmd gtk-window-decorator
    require_cmd xfwm4
  fi
  /usr/bin/python3 "$PROJECT_ROOT/scripts/xfce-magic-lamp.py" "$action"
}
