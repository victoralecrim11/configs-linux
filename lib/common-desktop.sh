#!/usr/bin/env bash
# Aplica recursos comuns dos perfis e delega os ajustes ao desktop ativo (Flatpak, fontes, botões,
# atalhos e gestos).
# Dependencias e preferencias comuns a todos os perfis.
# Ponto comum dos perfis: aplica fontes/Flatpak e despacha preferências somente ao desktop
# detectado.
setup_common_desktop() {
  setup_flatpak_discover
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "${1:-none}" whatsie; then
    setup_whatsie || warn "Whatsie incompleto; confira --verify-profile e o log."
  fi
  package_install_optional "Fontes comuns" fonts-firacode fonts-jetbrains-mono fonts-inter
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v fc-cache >/dev/null 2>&1; then fc-cache -f >/dev/null 2>&1 || warn "fc-cache falhou"; fi
  # Preferencias KDE sao por usuario e nao exigem root.
  if [[ "${DESKTOP_KIND:-other}" == kde ]] && kde_wayland_session_ok; then
    kde_dark_mode || warn "Nao foi possivel aplicar o modo escuro KDE."
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
    if command -v kwriteconfig6 >/dev/null 2>&1; then
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft ""
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight IAX
      # Confere se a dependência/componente já existe antes de escolher a próxima ação.
      if command -v qdbus6 >/dev/null 2>&1; then qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true; fi
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kdeglobals --group General --key font 'Inter,10,-1,5,50,0,0,0,0,0'
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kdeglobals --group General --key menuFont 'Inter,10,-1,5,50,0,0,0,0,0'
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kdeglobals --group General --key toolBarFont 'Inter,10,-1,5,50,0,0,0,0,0'
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kdeglobals --group General --key smallestReadableFont 'Inter,9,-1,5,50,0,0,0,0,0'
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kdeglobals --group General --key fixed 'JetBrains Mono,10,-1,5,50,0,0,0,0,0'
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file kdeglobals --group WM --key activeFont 'Inter,10,-1,5,75,0,0,0,0,0'
      info "Fontes KDE: Inter (interface) e JetBrains Mono (monoespacada); Fira Code instalada para editores."
    fi
    # Comportamento da Krema independente do tema visual.
    bash "$PROJECT_ROOT/scripts/configurar-clique-krema.sh" --apply ||
      warn "Nao foi possivel configurar clique para minimizar na Krema."
    bash "$PROJECT_ROOT/scripts/atalhos-windows-kde.sh" --apply ||
      warn "Atalhos nao foram aplicados integralmente; veja Configuracoes > Atalhos."
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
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
    # Win+V precisa de historico: CopyQ e seu popup, somente Cinnamon X11.
    if [[ "${XDG_SESSION_TYPE:-}" == x11 ]] && ! command -v copyq >/dev/null; then
      package_install_optional "Historico da area de transferencia Cinnamon" copyq
    fi
    bash "$PROJECT_ROOT/scripts/botoes-cinnamon.sh" --apply || warn "Botoes Cinnamon/GTK: execute scripts/botoes-cinnamon.sh --verify."
    bash "$PROJECT_ROOT/scripts/atalhos-windows-cinnamon.sh" --apply || warn "Atalhos Cinnamon: confira Configuracoes > Teclado."
    # Gestos nativos: somente em sessao/formato suportado, sem segundo cliente Touchégg.
    local gestures="$PROJECT_ROOT/scripts/gestos-touchpad-cinnamon.sh"
    if bash "$gestures" --supported >/dev/null 2>&1; then
      local -a gesture_deps=()
      # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
      # seguinte.
      command -v touchegg >/dev/null || gesture_deps+=(touchegg)
      # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
      # seguinte.
      command -v xdotool >/dev/null || gesture_deps+=(xdotool)
      if (( ${#gesture_deps[@]} )); then
        package_install_optional "Gestos touchpad Cinnamon" "${gesture_deps[@]}"
      fi
      # Confere se a dependência/componente já existe antes de escolher a próxima ação.
      if command -v touchegg >/dev/null && ! systemctl is-active --quiet touchegg.service; then
        # Consulta ou altera somente a unidade systemd explicitamente indicada.
        sudo systemctl enable --now touchegg.service || warn "Touchégg indisponivel; confira o servico."
      fi
      bash "$gestures" --apply || warn "Gestos touchpad nao aplicados integralmente; confira Configuracoes > Gestos."
    else
      info "Gestos personalizados: sessao/formato Cinnamon nao suportado; configuracao existente preservada."
    fi
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  elif [[ "${DESKTOP_KIND:-other}" == xfce ]]; then
    bash "$PROJECT_ROOT/scripts/xfce-taskbar.sh" icons ||
      warn "Barra XFCE nao configurada; execute bash install.sh --xfce-taskbar icons na sessao grafica."
  else
    info "Desktop nao-KDE: fontes instaladas; configuracoes visuais e atalhos KDE preservados."
  fi
}
