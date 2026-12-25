#!/usr/bin/env bash
# Dependencias e preferencias comuns a todos os perfis.
setup_common_desktop() {
  setup_flatpak_discover
  package_install_optional "Fontes comuns" fonts-firacode fonts-jetbrains-mono fonts-inter
  if command -v fc-cache >/dev/null 2>&1; then fc-cache -f >/dev/null 2>&1 || warn "fc-cache falhou"; fi
  # Preferencias KDE sao por usuario e nao exigem root.
  if [[ "${DESKTOP_KIND:-other}" == kde ]] && kde_wayland_session_ok; then
    if command -v kwriteconfig6 >/dev/null 2>&1; then
      kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft ""
      kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight IAX
      if command -v qdbus6 >/dev/null 2>&1; then qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true; fi
      kwriteconfig6 --file kdeglobals --group General --key font 'Inter,10,-1,5,50,0,0,0,0,0'
      kwriteconfig6 --file kdeglobals --group General --key menuFont 'Inter,10,-1,5,50,0,0,0,0,0'
      kwriteconfig6 --file kdeglobals --group General --key toolBarFont 'Inter,10,-1,5,50,0,0,0,0,0'
      kwriteconfig6 --file kdeglobals --group General --key smallestReadableFont 'Inter,9,-1,5,50,0,0,0,0,0'
      kwriteconfig6 --file kdeglobals --group General --key fixed 'JetBrains Mono,10,-1,5,50,0,0,0,0,0'
      kwriteconfig6 --file kdeglobals --group WM --key activeFont 'Inter,10,-1,5,75,0,0,0,0,0'
      info "Fontes KDE: Inter (interface) e JetBrains Mono (monoespacada); Fira Code instalada para editores."
    fi
    # Comportamento da Krema independente do tema visual.
    bash "$PROJECT_ROOT/scripts/configurar-clique-krema.sh" --apply ||
      warn "Nao foi possivel configurar clique para minimizar na Krema."
    bash "$PROJECT_ROOT/scripts/atalhos-windows-kde.sh" --apply ||
      warn "Atalhos nao foram aplicados integralmente; veja Configuracoes > Atalhos."
  elif [[ "${DESKTOP_KIND:-other}" == cinnamon ]] && cinnamon_session_ok; then
    # The shortcut installer backs up dconf before writing. Do not rely on a
    # previously installed Premium profile or an optional desktop package.
    if ! command -v dconf >/dev/null; then
      package_install_optional "Backup de atalhos Cinnamon" dconf-cli
    fi
    # Ctrl+Shift+Esc needs a real graphical task manager. Reuse a compatible
    # existing app; otherwise try the preferred native package, without removals.
    if ! command -v gnome-system-monitor >/dev/null &&
       ! command -v mate-system-monitor >/dev/null &&
       ! command -v xfce4-taskmanager >/dev/null; then
      package_install_optional "Gerenciador de tarefas Cinnamon" gnome-system-monitor
    fi
    gsettings set org.cinnamon.desktop.wm.preferences button-layout ":minimize,maximize,close" || warn "Nao foi possivel configurar botoes Cinnamon."
    bash "$PROJECT_ROOT/scripts/atalhos-windows-cinnamon.sh" --apply || warn "Atalhos Cinnamon: confira Configuracoes > Teclado."
  else
    info "Desktop nao-KDE: fontes instaladas; configuracoes visuais e atalhos KDE preservados."
  fi
}
