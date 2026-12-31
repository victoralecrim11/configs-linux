#!/usr/bin/env bash
# Lista e instala ferramentas opcionais de busca, hardware, diagnóstico de memória e Wine.
# Ferramentas sob demanda; nenhum agente de monitoramento permanente criado aqui.
# Enumera os nomes lógicos das ferramentas opcionais de sistema.
system_tools_packages() {
  printf '%s\n' plocate ripgrep inxi lshw smartmontools nvme-cli lm-sensors \
    htop btop smem powertop fio
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "${DESKTOP_KIND:-other}" != other ]]; then
    printf '%s\n' wine gsmartcontrol gnome-disk-utility
    # Compatibilidade: sem marcador, inventario historico requer CPU-X nativo.
    [[ ",${1:-none}," == *,system-tools-flatpak,* ]] || printf '%s\n' cpu-x
  fi
}
# Mostra o conjunto de ferramentas resolvido sem iniciar instalação.
system_tools_plan() {
  info "Ferramentas de sistema: $(system_tools_packages "${1:-none}" | while IFS= read -r pkg; do package_resolve "$pkg"; done | paste -sd ' ' -)"
  if [[ "${DESKTOP_KIND:-other}" != other && ",${1:-none}," == *,system-tools-flatpak,* ]]; then
    info "CPU-X via Flatpak (io.github.thetumultuousunicornofdarkness.cpu-x); dados privilegiados podem ser limitados; inxi/lshw nativos preservados."
  fi
  info "Wine via repositorios nativos; nao habilita multilib/i386 automaticamente."
  info "Diagnostico RAM: --diagnose-ram; ajustes opcionais: --optimize-ram (confirmacao por grupo)."
}
# Instala e verifica as ferramentas de sistema dos repositórios configurados.
setup_system_tools() {
  local -a tools
  # Carrega a saída da consulta em array para preservar um item por linha.
  mapfile -t tools < <(system_tools_packages "${1:-none}")
  local result=0
  package_install_optional "Busca, hardware e diagnostico de sistema" "${tools[@]}" || result=1
  if [[ "${DESKTOP_KIND:-other}" != other && ",${1:-none}," == *,system-tools-flatpak,* ]]; then
    flatpak_install_app io.github.thetumultuousunicornofdarkness.cpu-x || result=1
  fi
  # plocate usa timer/indexacao periodica do pacote; nao force updatedb no boot.
  # Wine nao deve inicializar prefixos nem executar programas durante setup.
  if [[ "$(package_family)" == apt && "${DESKTOP_KIND:-other}" != other ]] &&
     [[ "$(dpkg --print-architecture)" == amd64 ]] &&
     ! dpkg --print-foreign-architectures | grep -Fxq i386; then
    info "Wine: arquitetura i386 nao habilitada; suporte a programas Windows 32-bit depende da versao do Wine e dos pacotes da distro."
  fi
  return "$result"
}
