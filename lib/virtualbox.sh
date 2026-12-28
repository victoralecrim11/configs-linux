#!/usr/bin/env bash
# Seleciona e instala VirtualBox e dependências de drivers compatíveis com o backend do host.
# VirtualBox: Oracle APT para bases conhecidas e pacotes nativos nos demais backends.
# Nao modifica KVM, Secure Boot, grupos, VMs, Extension Pack ou configuracao de boot.
# Determina a base APT suportada para VirtualBox.
virtualbox_apt_suite() {
  local suite=""
  # Seleciona a implementação aplicável ao valor de "${DISTRO_BACKEND:-}"; os demais casos seguem os
  # seus próprios caminhos.
  case "${DISTRO_BACKEND:-}" in
    lmde) case "${DISTRO_VERSION:-}" in 7|7.*) suite=trixie ;; 6|6.*) suite=bookworm ;; esac ;;
    mint) suite="${DISTRO_UBUNTU_CODENAME:-}" ;;
    debian|ubuntu) suite="${DISTRO_CODENAME:-}" ;;
  esac
  if [[ -z "$suite" ]]; then
    # Seleciona a implementação aplicável ao valor de "${DISTRO_BACKEND:-}:${DISTRO_VERSION:-}"; os
    # demais casos seguem os seus próprios caminhos.
    case "${DISTRO_BACKEND:-}:${DISTRO_VERSION:-}" in
      debian:13|debian:13.*) suite=trixie ;;
      debian:12|debian:12.*) suite=bookworm ;;
      debian:11|debian:11.*) suite=bullseye ;;
      ubuntu:26.04|ubuntu:26.04.*) suite=resolute ;;
      ubuntu:24.04|ubuntu:24.04.*|mint:22|mint:22.*) suite=noble ;;
      ubuntu:22.04|ubuntu:22.04.*|mint:21|mint:21.*) suite=jammy ;;
    esac
  fi
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$suite" =~ ^[a-z][a-z0-9-]*$ ]] || return 1
  printf '%s\n' "$suite"
}
# Detecta uma instalação VirtualBox existente.
virtualbox_installed() { command -v VBoxManage >/dev/null && VBoxManage --version >/dev/null 2>&1; }
# Confere a disponibilidade do módulo/driver previsto para o kernel.
virtualbox_driver_available() { command -v modinfo >/dev/null && modinfo -k "$(uname -r)" vboxdrv >/dev/null 2>&1; }
# Mostra candidatos VirtualBox e condicionantes da distro.
virtualbox_plan() {
  local suite
  info "VirtualBox: virtualizacao de maquinas virtuais (host x86_64)."
  # Seleciona a implementação aplicável ao valor de "$(package_family)"; os demais casos seguem os
  # seus próprios caminhos.
  case "$(package_family)" in
    apt) if suite="$(virtualbox_apt_suite)"; then info "VirtualBox: repositorio Oracle APT assinado, suite $suite; pacote amd64 e headers do kernel."
         else info "VirtualBox: somente pacote nativo; base Oracle nao identificada."; fi ;;
    pacman) info "VirtualBox: virtualbox, virtualbox-host-dkms e headers do kernel ativo." ;;
    dnf|zypper) info "VirtualBox: pacote e modulos dos repositorios RPM ja configurados, quando disponiveis." ;;
  esac
  info "VirtualBox: preserva KVM/Docker, VMs existentes e Secure Boot; Extension Pack nao incluido."
}
# Transfere o artefato VirtualBox para o staging temporário.
virtualbox_fetch() { curl --proto '=https' --proto-redir '=https' --fail --show-error --location --retry 2 "$1" -o "$2"; }
# Configura fonte Oracle autenticada quando a base APT é elegível.
virtualbox_apt_repo() (
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local suite="$1" work key=/etc/apt/keyrings/virtualbox-hybrid.asc source_file=/etc/apt/sources.list.d/virtualbox-hybrid.sources
  # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
  # ocorreu.
  if sudo grep -Rqs 'download.virtualbox.org/virtualbox/debian' /etc/apt/sources.list.d/ /etc/apt/sources.list 2>/dev/null; then
    info "Fonte VirtualBox existente; preservando (verifique a suite se houver falha)."; return 0
  fi
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Adicionar repositorio assinado da Oracle para VirtualBox ($suite)?" || return 1
  package_install_safe "Assinatura VirtualBox" curl gnupg ca-certificates || return 1
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  work="$(mktemp -d)" || return 1
  # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
  trap 'rm -rf -- "$work"' EXIT
  virtualbox_fetch https://download.virtualbox.org/virtualbox/debian/oracle_vbox_2016.asc "$work/key.asc" || return 1
  local fingerprint
  # Obtém o identificador de integridade/assinatura que será comparado antes de usar o artefato.
  fingerprint="$(gpg --batch --with-colons --show-keys "$work/key.asc" 2>/dev/null | awk -F: '$1=="pub"{p=1} $1=="fpr" && p{print $10;p=0}')" || return 1
  [[ "$fingerprint" == B9F8D658297AF3EFC18D5CDFA2F683C52980AECF ]] || { warn "Fingerprint Oracle inesperado."; return 1; }
  virtualbox_fetch "https://download.virtualbox.org/virtualbox/debian/dists/$suite/InRelease" "$work/InRelease" || { warn "Suite Oracle $suite indisponivel."; return 1; }
  printf 'Types: deb\nURIs: https://download.virtualbox.org/virtualbox/debian\nSuites: %s\nComponents: contrib\nArchitectures: amd64\nSigned-By: %s\n' "$suite" "$key" > "$work/virtualbox.sources"
  [[ ! -e "$source_file" && ! -L "$source_file" && ! -e "$key" && ! -L "$key" ]] || { warn "Fonte/chave existente; preservada."; return 1; }
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  sudo install -d -m 0755 /etc/apt/keyrings || return 1
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  sudo install -m 0644 "$work/key.asc" "$key" || return 1
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  sudo install -m 0644 "$work/virtualbox.sources" "$source_file" || { sudo rm -f -- "$key"; return 1; }
  # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
  # ocorreu.
  if ! sudo apt-get -o APT::Update::Error-Mode=any update; then
    sudo rm -f -- "$source_file" "$key"
    warn "Indice Oracle falhou; fonte nova retirada."; return 1
  fi
)
# Escolhe pacote VirtualBox disponível na base suportada.
virtualbox_apt_pick() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local suite="$1" pkg version
  # Escolhe a serie mais recente proveniente exatamente da suite Oracle correta.
  while IFS= read -r pkg; do
    version="$(LC_ALL=C apt-cache madison "$pkg" | awk -F'|' -v suite="$suite" '$3 ~ /https?:\/\/download\.virtualbox\.org\/virtualbox\/debian[[:space:]]/ && $3 ~ ("[[:space:]]" suite "/contrib[[:space:]]+amd64[[:space:]]") {gsub(/^[[:space:]]+|[[:space:]]+$/, "", $2); print $2; exit}')" || continue
    if [[ -n "$version" && "$version" =~ ^[a-zA-Z0-9.+:~_-]+$ ]]; then printf '%s=%s\n' "$pkg" "$version"; return 0; fi
  done < <(apt-cache pkgnames virtualbox- | awk '/^virtualbox-[0-9]+\.[0-9]+$/' | sort -Vr)
  return 1
}
# Instala VirtualBox pelo APT sem remover componentes existentes.
virtualbox_install_apt() {
  local suite pkg headers="linux-headers-$(uname -r)"
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$(dpkg --print-architecture)" == amd64 ]] || return 1
  apt_update
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if ! package_native_available "$headers" && ! package_native_installed "$headers" && [[ ! -e "/lib/modules/$(uname -r)/build/Makefile" ]]; then
    warn "Headers do kernel ativo indisponiveis; atualize/reinicie o kernel antes do VirtualBox."; return 1
  fi
  if suite="$(virtualbox_apt_suite)"; then
    virtualbox_apt_repo "$suite" || return 1
    APT_UPDATED=0; apt_update
    pkg="$(virtualbox_apt_pick "$suite")" || { warn "Nenhum pacote Oracle VirtualBox disponivel."; return 1; }
  else
    pkg=virtualbox
    package_native_available "$pkg" || { warn "VirtualBox indisponivel nos repositorios configurados."; return 1; }
  fi
  local -a deps=(build-essential dkms)
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -e "/lib/modules/$(uname -r)/build/Makefile" ]]; then deps+=("$headers"); fi
  local dep
  # Percorre os itens disponíveis, usando dep como o elemento corrente de cada iteração.
  for dep in "${deps[@]}"; do
    package_pick "$dep" >/dev/null || { warn "Dependencia VirtualBox indisponivel: $dep"; return 1; }
  done
  # A versao exata garante que uma fonte existente de outra suite nao seja usada.
  LC_ALL=C apt-get --simulate --no-remove install "${deps[@]}" "$pkg" || return 1
  profile_apt_install --no-remove install -y "${deps[@]}" "$pkg"
}
# Instala VirtualBox e módulos compatíveis pelo Pacman.
virtualbox_install_pacman() {
  local base headers
  base="$(cat "/usr/lib/modules/$(uname -r)/pkgbase" 2>/dev/null)" || { warn "Nao foi possivel identificar o pacote do kernel ativo; reinicie apos atualizar."; return 1; }
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$base" =~ ^[a-zA-Z0-9._+-]+$ ]] || return 1
  headers="$base-headers"
  package_install_safe "VirtualBox e modulos DKMS" virtualbox virtualbox-host-dkms "$headers"
}
# Instala VirtualBox via backend RPM compatível.
virtualbox_install_rpm() {
  # Seleciona a implementação aplicável ao valor de "$(package_family)"; os demais casos seguem os
  # seus próprios caminhos.
  case "$(package_family)" in
    dnf) package_native_available VirtualBox && package_native_available akmod-VirtualBox || { warn "VirtualBox/akmod-VirtualBox indisponiveis nos repositorios DNF configurados."; return 1; }
         package_install_safe "VirtualBox" VirtualBox akmod-VirtualBox ;;
    zypper) package_native_available virtualbox && package_native_available virtualbox-qt || { warn "VirtualBox/virtualbox-qt indisponiveis nos repositorios Zypper configurados."; return 1; }
         package_install_safe "VirtualBox" virtualbox virtualbox-qt ;;
  esac
}
# Coordena instalação do pacote e driver disponível sem prometer compatibilidade de qualquer kernel.
setup_virtualbox() {
  if virtualbox_installed; then
    info "VirtualBox ja instalado; preservando versao e VMs existentes."
  else
    [[ "$(uname -m)" == x86_64 ]] || { warn "Instalacao automatica VirtualBox limitada a x86_64."; return 1; }
    # Seleciona a implementação aplicável ao valor de "$(package_family)"; os demais casos seguem os
    # seus próprios caminhos.
    case "$(package_family)" in
      apt) virtualbox_install_apt || return 1 ;;
      pacman) virtualbox_install_pacman || return 1 ;;
      dnf|zypper) virtualbox_install_rpm || return 1 ;;
      *) return 1 ;;
    esac
    virtualbox_installed || { warn "VirtualBox nao encontrado apos a instalacao."; return 1; }
  fi
  if ! virtualbox_driver_available; then warn "Modulo vboxdrv nao encontrado para o kernel ativo. Reinicie e verifique headers/compilacao e Secure Boot."; return 1; fi
  if [[ ! -c /dev/vboxdrv ]]; then warn "Modulo vboxdrv nao carregado; reinicie e verifique Secure Boot/assinatura se necessario."; fi
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -d /sys/module/kvm_intel || -d /sys/module/kvm_amd ]]; then warn "KVM ativo: se a VM nao iniciar, verifique conflito de virtualizacao. Docker Desktop/KVM nao serao alterados."; fi
  info "VirtualBox disponivel: $(VBoxManage --version 2>/dev/null). Nenhuma VM iniciada."
}
