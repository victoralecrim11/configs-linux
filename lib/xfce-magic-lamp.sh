#!/usr/bin/env bash
# Valida Mint XFCE X11, instala dependências Compiz apenas no modo on e delega os ajustes ao script
# Gio.
# Modo isolado: nao altera perfis Premium/Full nem usa autostart extra.
# Confirma Mint base Ubuntu, XFCE, X11 e barramento da sessão.
xfce_magic_lamp_session_ok() {
  [[ "$DISTRO_BACKEND" == mint && "$DESKTOP_KIND" == xfce &&
     "${XDG_SESSION_TYPE:-}" == x11 && -n "${DISPLAY:-}" &&
     -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]
}
# Lista dependências Compiz necessárias para o efeito Magic Lamp.
xfce_magic_lamp_packages() {
  printf '%s\n' compiz compiz-plugins-default compiz-plugins compiz-gnome compizconfig-settings-manager python3-gi
}
# Processa on/off/status, valida requisitos, instala dependências apenas no on e chama Gio.
xfce_magic_lamp_run() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local action="$1" pkg
  local -a packages
  xfce_magic_lamp_session_ok || die "Magic Lamp XFCE exige Linux Mint (base Ubuntu), XFCE X11 e terminal da sessao grafica."
  # Se a simulação estiver ativa, mantém a operação sem escrita; não avance para a instalação real.
  if (( DRY_RUN )); then
    # Seleciona a implementação aplicável ao valor de "$action"; os demais casos seguem os seus
    # próprios caminhos.
    case "$action" in
      on) info "SIMULACAO: instalar Compiz e configurar Magic Lamp no perfil Mint (350 ms). Pacotes: $(xfce_magic_lamp_packages | paste -sd ' ' -). Selecionar Compiz somente no proximo login; sem alterar a sessao atual." ;;
      off) info "SIMULACAO: restaurar backup do Magic Lamp e gerenciador anterior, sem remover pacotes." ;;
      status) info "SIMULACAO: consultar selecao do WM e backup, sem alteracoes." ;;
    esac
    return 0
  fi
  # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
  [[ "$EUID" -ne 0 ]] || die "Nao execute com sudo bash."
  if [[ "$action" == on ]]; then
    # Barreira de segurança: condições inválidas encerram a operação antes das próximas alterações.
    [[ "${COMPIZ_CONFIG_PROFILE:-}" == mint ]] || die "Perfil Compiz Mint nao confirmado; abra o terminal do XFCE apos login."
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    command -v window-manager-launcher >/dev/null || die "Integracao mintdesktop indisponivel."
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    require_cmd sudo
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    require_cmd apt-cache
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    require_cmd apt-get
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    require_cmd dpkg-query
    # Carrega a saída da consulta em array para preservar um item por linha.
    mapfile -t packages < <(xfce_magic_lamp_packages)
    # Solicita/renova a autenticação sudo antes das ações administrativas necessárias.
    sudo -v || die "Autenticacao administrativa falhou."
    apt_update
    # Percorre os itens disponíveis, usando pkg como o elemento corrente de cada iteração.
    for pkg in "${packages[@]}"; do
      package_pick "$pkg" >/dev/null || die "Pacote indispensavel indisponivel: $pkg. Sem trocar WM."
    done
    apt_install_safe "Magic Lamp XFCE" "${packages[@]}"
    # Percorre os itens disponíveis, usando pkg como o elemento corrente de cada iteração.
    for pkg in "${packages[@]}"; do
      has_package "$pkg" || die "Pacote indispensavel ausente: $pkg. Sem trocar WM."
    done
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    require_cmd compiz
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    require_cmd gtk-window-decorator
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    require_cmd xfwm4
  fi
  /usr/bin/python3 "$PROJECT_ROOT/scripts/xfce-magic-lamp.py" "$action"
}
