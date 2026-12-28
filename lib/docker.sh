#!/usr/bin/env bash
# Seleciona Docker Engine, Compose, Buildx e Desktop conforme a distribuição, arquitetura e
# disponibilidade de virtualização.
# Docker Engine nativo + Compose/Buildx; Desktop opcional, sem autostart/login.
# Nao migra engines/Podman nem remove dados, pacotes ou contextos existentes.
# Resolve base Debian/Ubuntu e codinome corretos para o feed Docker; não confunde Mint com Ubuntu.
docker_apt_base() {
  local base suite
  # Seleciona a implementação aplicável ao valor de "${DISTRO_BACKEND:-}"; os demais casos seguem os
  # seus próprios caminhos.
  case "${DISTRO_BACKEND:-}" in
    ubuntu) base=ubuntu; suite="${DISTRO_CODENAME:-}" ;;
    mint) base=ubuntu; suite="${DISTRO_UBUNTU_CODENAME:-}" ;;
    debian) base=debian; suite="${DISTRO_CODENAME:-}"
      [[ -n "$suite" ]] || case "${DISTRO_VERSION:-}" in 12|12.*) suite=bookworm ;; 13|13.*) suite=trixie ;; esac ;;
    lmde) base=debian; case "${DISTRO_VERSION:-}" in 7|7.*) suite=trixie ;; 6|6.*) suite=bookworm ;; *) return 1 ;; esac ;;
    *) return 1 ;;
  esac
  [[ -n "$suite" ]] || case "$base:${DISTRO_VERSION:-}" in
    ubuntu:24.04) [[ "$DISTRO_BACKEND" == ubuntu ]] && suite=noble ;;
    ubuntu:22.04) [[ "$DISTRO_BACKEND" == ubuntu ]] && suite=jammy ;;
    ubuntu:26.04) [[ "$DISTRO_BACKEND" == ubuntu ]] && suite=resolute ;;
    ubuntu:22.3) [[ "$DISTRO_BACKEND" == mint ]] && suite=noble ;;
  esac
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$suite" =~ ^[a-z][a-z0-9-]*$ ]] || return 1
  printf '%s %s\n' "$base" "$suite"
}
# Verifica a presença do Docker Engine pelo executável e pacote esperado.
docker_engine_installed() {
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v dockerd >/dev/null && command -v docker >/dev/null &&
    dockerd --version 2>/dev/null | grep -q '^Docker version ' &&
    docker --version 2>/dev/null | grep -q '^Docker version '
}
# Verifica o plugin Docker Compose.
docker_compose_installed() { docker compose version >/dev/null 2>&1; }
# Verifica a disponibilidade do plugin Buildx.
docker_buildx_installed() { docker buildx version >/dev/null 2>&1; }
# Detecta o aplicativo Docker Desktop existente.
docker_desktop_installed() {
  package_native_installed docker-desktop && [[ -d /opt/docker-desktop ]]
}
# Seleciona nome e tipo do artefato Docker Desktop da arquitetura/backend suportado.
docker_desktop_asset() {
  # Seleciona a implementação aplicável ao valor de "${DISTRO_BACKEND:-}"; os demais casos seguem os
  # seus próprios caminhos.
  case "${DISTRO_BACKEND:-}" in
    ubuntu|debian|mint|lmde) printf '%s\n' docker-desktop-amd64.deb ;;
    fedora) printf '%s\n' docker-desktop-x86_64.rpm ;;
    cachyos|pacman) printf '%s\n' docker-desktop-x86_64.pkg.tar.zst ;;
    *) return 1 ;;
  esac
}
# Apresenta as etapas Docker solicitadas sem executar instalação.
docker_plan() {
  local base
  info "Docker Engine + Docker CLI + Compose (docker compose) + Buildx."
  # Seleciona a implementação aplicável ao valor de "$(package_family)"; os demais casos seguem os
  # seus próprios caminhos.
  case "$(package_family)" in
    apt) if base="$(docker_apt_base)"; then info "Docker: repositorio oficial assinado ($base); preserva instalacoes existentes."
         else info "Docker: pacotes nativos; base APT oficial nao identificada."; fi ;;
    dnf) info "Docker: CE oficial no Fedora ou pacotes nativos nos demais RPM." ;;
    pacman) info "Docker: pacotes nativos Pacman (docker, docker-compose, docker-buildx)." ;;
    zypper) info "Docker: pacotes nativos Zypper." ;;
  esac
  if (( ${WITH_DOCKER_DESKTOP:-0} )); then
    # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
    if docker_desktop_asset >/dev/null && [[ "${DESKTOP_KIND:-other}" != other ]]; then
      info "Docker Desktop: $(docker_desktop_asset), checksum oficial, x86_64 e KVM; Arch/CachyOS experimental, Mint/LMDE derivados."
    else warn "Docker Desktop: plataforma/sessao nao suportada; Engine continua disponivel."; fi
  else
    info "Docker Desktop opcional: --with-docker-desktop."
  fi
  info "Docker: sem alteracao automatica de contextos, grupos privilegiados ou autostart; confirme o inicio dos servicos separadamente."
}
# Baixa artefato Docker via HTTPS para área temporária.
docker_fetch() {
  # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
  curl --proto '=https' --proto-redir '=https' --fail --show-error --location --retry 2 "$1" -o "$2"
}
# Valida a impressão digital da chave oficial antes de configurar o feed.
docker_key_matches() {
  local actual
  actual="$(gpg --batch --with-colons --show-keys "$1" 2>/dev/null | awk -F: '$1=="pub"{nextkey=1} $1=="fpr" && nextkey{print $10; nextkey=0}')" || return 1
  [[ "$actual" == "$2" ]]
}
# Configura repositório oficial Docker CE no APT quando a base é reconhecida.
docker_apt_repo() (
  local base suite arch work source_file=/etc/apt/sources.list.d/docker-hybrid.sources key=/etc/apt/keyrings/docker-hybrid.asc
  # Lê o valor/registro sem interpretar escapes de barra invertida.
  read -r base suite <<< "$(docker_apt_base)" || return 1
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -n "$base" && -n "$suite" ]] || return 1
  arch="$(dpkg --print-architecture)" || return 1
  # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
  # ocorreu.
  if sudo grep -Rqs "download.docker.com/linux/$base" /etc/apt/sources.list.d/ /etc/apt/sources.list 2>/dev/null; then
    info "Repositorio Docker ja configurado; preservando."; return 0
  fi
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Adicionar repositorio oficial Docker para $base $suite?" || return 1
  package_install_safe "Assinatura Docker" curl gnupg ca-certificates || return 1
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  work="$(mktemp -d)" || return 1
  # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
  trap 'rm -rf -- "$work"' EXIT
  docker_fetch "https://download.docker.com/linux/$base/gpg" "$work/key.asc" || return 1
  docker_key_matches "$work/key.asc" 9DC858229FC7DD38854AE2D88D81803C0EBFCD88 || { warn "Fingerprint Docker APT inesperado."; return 1; }
  # Confirma que a suite existe antes de adicionar uma fonte persistente.
  docker_fetch "https://download.docker.com/linux/$base/dists/$suite/InRelease" "$work/InRelease" || return 1
  printf 'Types: deb\nURIs: https://download.docker.com/linux/%s\nSuites: %s\nComponents: stable\nArchitectures: %s\nSigned-By: %s\n' "$base" "$suite" "$arch" "$key" > "$work/docker.sources"
  [[ ! -e "$source_file" && ! -L "$source_file" && ! -e "$key" && ! -L "$key" ]] || { warn "Fonte/chave Docker existente; preservada."; return 1; }
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  sudo install -d -m 0755 /etc/apt/keyrings || return 1
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  sudo install -m 0644 "$work/key.asc" "$key" || return 1
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  sudo install -m 0644 "$work/docker.sources" "$source_file" || { sudo rm -f -- "$key"; return 1; }
  # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
  # ocorreu.
  if ! sudo apt-get -o APT::Update::Error-Mode=any update; then
    sudo rm -f -- "$source_file" "$key"
    warn "Indice Docker falhou; fonte nova retirada."; return 1
  fi
)
# Prepara repositório Docker CE para Fedora compatível.
docker_fedora_repo() (
  local work repo=/etc/yum.repos.d/docker-hybrid.repo key=/etc/pki/rpm-gpg/RPM-GPG-KEY-docker-hybrid
  # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
  # ocorreu.
  if sudo grep -Rqs 'download.docker.com/linux/fedora' /etc/yum.repos.d/ 2>/dev/null; then
    info "Repositorio Docker ja configurado; preservando."; return 0
  fi
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Adicionar repositorio oficial Docker CE para Fedora?" || return 1
  package_install_safe "Assinatura Docker" curl gnupg ca-certificates || return 1
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  work="$(mktemp -d)" || return 1
  # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
  trap 'rm -rf -- "$work"' EXIT
  docker_fetch https://download.docker.com/linux/fedora/gpg "$work/key" || return 1
  docker_key_matches "$work/key" 060A61C51B558A7F742B77AAC52FEB6B621E9F35 || { warn "Fingerprint Docker RPM inesperado."; return 1; }
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ ! -e "$repo" && ! -L "$repo" && ! -e "$key" && ! -L "$key" ]] || return 1
  printf '[docker-ce-stable]\nname=Docker CE Stable\nbaseurl=https://download.docker.com/linux/fedora/$releasever/$basearch/stable\nenabled=1\ngpgcheck=1\ngpgkey=file://%s\n' "$key" > "$work/docker.repo"
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  sudo install -m 0644 "$work/key" "$key" || return 1
  # Cria/copia o recurso com as permissões explícitas previstas para o seu destino.
  sudo install -m 0644 "$work/docker.repo" "$repo" || { sudo rm -f -- "$key"; return 1; }
  # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
  # ocorreu.
  if ! sudo dnf -q --disablerepo='*' --enablerepo=docker-ce-stable makecache; then
    sudo rm -f -- "$repo" "$key"
    warn "Indice Docker falhou; fonte nova retirada."; return 1
  fi
)
# Seleciona o feed Docker suportado ou preserva os repositórios nativos.
docker_prepare_vendor_repo() {
  # Seleciona a implementação aplicável ao valor de "${DISTRO_BACKEND:-}"; os demais casos seguem os
  # seus próprios caminhos.
  case "${DISTRO_BACKEND:-}" in
    ubuntu|debian|mint|lmde) docker_apt_base >/dev/null && docker_apt_repo || return 1; APT_UPDATED=0 ;;
    fedora) docker_fedora_repo || return 1 ;;
    *) return 1 ;;
  esac
}
# Instala Engine, Compose e Buildx sem remover Podman ou dados dos containers.
setup_docker_engine() {
  local official=0
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if has_package podman-docker; then
    warn "podman-docker presente; nao instalarei Docker para evitar conflitos."; return 1
  fi
  if docker_engine_installed; then
    info "Docker Engine existente preservado."
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  elif has_package docker.io || has_package docker-ce; then
    warn "Pacote Docker existente; preservando e verificando executaveis."
  elif docker_prepare_vendor_repo; then
    official=1
    package_install_optional "Docker CE" docker-ce docker-ce-cli containerd.io docker-compose-plugin docker-buildx-plugin || return 1
  else
    package_install_optional "Docker Engine da distribuicao" docker.io || return 1
  fi
  if (( !official )); then
    if ! docker_compose_installed; then package_install_optional "Docker Compose" docker-compose-v2 || return 1; fi
    if ! docker_buildx_installed; then package_install_optional "Docker Buildx" docker-buildx-plugin || return 1; fi
  fi
  docker_engine_installed && docker_compose_installed && docker_buildx_installed || {
    warn "Engine, Compose ou Buildx incompleto; consulte --verify-profile."; return 1; }
  info "Docker Engine instalado. Para iniciar se necessario: sudo systemctl start docker"
  info "Use sudo docker --context default run hello-world; grupo docker concede privilegios equivalentes a root."
}
# Release fixada na origem oficial (checksums.txt do build 247973).
# Atualize build e hashes juntos consultando https://docs.docker.com/desktop/release-notes/.
# Seleciona a soma SHA-256 esperada do artefato Desktop fixado.
docker_desktop_sha256() {
  # Seleciona a implementação aplicável ao valor de "$1"; os demais casos seguem os seus próprios
  # caminhos.
  case "$1" in
    docker-desktop-amd64.deb) echo adefd45681a224a57734e818476b9b2e45a4c00ad74afbe232831e3acdab46af ;;
    docker-desktop-x86_64.rpm) echo d45e35643b8ce3462e77ff08d85f03995537017feb5562e9f94d10c67b72cbac ;;
    docker-desktop-x86_64.pkg.tar.zst) echo b439a613cf1a97a4dbba8c957506617bbcd4edb6629ba9e5d8caf19ac40e14f4 ;;
    *) return 1 ;;
  esac
}
# Verifica requisitos de arquitetura, memória, sessão e virtualização antes do Desktop.
docker_desktop_preflight() {
  [[ "${DESKTOP_KIND:-other}" != other && "$(uname -m)" == x86_64 ]] || { warn "Docker Desktop exige desktop x86_64."; return 1; }
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v systemctl >/dev/null && [[ -d /run/systemd/system ]] || { warn "Docker Desktop exige systemd."; return 1; }
  [[ -c /dev/kvm ]] || { warn "KVM indisponivel. Habilite VT-x/AMD-V e carregue modulo KVM; Desktop nao instalado."; return 1; }
  [[ "$(awk '/^MemTotal:/{print $2}' /proc/meminfo)" -ge 3800000 ]] || { warn "Docker Desktop exige pelo menos 4 GB RAM."; return 1; }
}
# Simula e valida a transação RPM do artefato local antes de instalar.
docker_install_local_rpm() {
  local simulation rc=0
  simulation="$(LC_ALL=C sudo dnf --assumeno install "$1" 2>&1)" || rc=$?
  if (( rc != 0 )) && ! grep -qi 'Transaction Summary' <<< "$simulation"; then warn "$simulation"; return 1; fi
  if grep -Eiq '^[[:space:]]*(Removing|Remove|Erasing|Removed|Obsoleting|Replacing)([[:space:]:]|$)|packages? to remove|[1-9][0-9]*[[:space:]]+packages? (to be )?removed' <<< "$simulation"; then
    warn "Transacao Docker Desktop removeria/substituiria pacotes; cancelada."; return 1
  fi
  profile_rpm_install dnf install "$1"
}
# Baixa e valida Docker Desktop, somente quando requisitos e pacote correspondem.
setup_docker_desktop() (
  local asset sha work file
  if docker_desktop_installed; then info "Docker Desktop ja instalado; preservado."; return 0; fi
  asset="$(docker_desktop_asset)" || { warn "Docker Desktop indisponivel para este backend."; return 1; }
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if has_package podman-docker; then warn "podman-docker presente; Desktop ignorado por conflito."; return 1; fi
  docker_desktop_preflight || return 1
  # Seleciona a implementação aplicável ao valor de "${DISTRO_BACKEND:-}"; os demais casos seguem os
  # seus próprios caminhos.
  case "${DISTRO_BACKEND:-}" in
    mint|lmde|cachyos|pacman) warn "Docker Desktop em derivados/Arch e experimental ou nao homologado separadamente." ;;
  esac
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Instalar Docker Desktop (VM KVM, aplicativo e licenca separados)? Nao sera iniciado automaticamente pelo script." || return 1
  # Seleciona a implementação aplicável ao valor de "$(package_family)"; os demais casos seguem os
  # seus próprios caminhos.
  case "$(package_family)" in
    apt|dnf)
      # Confere se a dependência/componente já existe antes de escolher a próxima ação.
      if ! package_native_installed docker-ce-cli; then
        docker_prepare_vendor_repo || { warn "Repositorio Docker CE necessario ao Desktop indisponivel."; return 1; }
      fi
      # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
      if [[ "${DESKTOP_KIND:-other}" != gnome ]]; then package_install_optional "Terminal Docker Desktop" gnome-terminal || return 1; fi ;;
  esac
  package_install_optional "Ferramentas Docker Desktop" curl ca-certificates pass || return 1
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  work="$(mktemp -d)" || return 1
  # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
  trap 'rm -rf -- "$work"' EXIT
  file="$work/$asset"
  sha="$(docker_desktop_sha256 "$asset")" || return 1
  docker_fetch "https://desktop.docker.com/linux/main/amd64/247973/$asset" "$file" || return 1
  printf '%s  %s\n' "$sha" "$file" | sha256sum -c - || { warn "Checksum Docker Desktop invalido."; return 1; }
  # Seleciona a implementação aplicável ao valor de "$(package_family)"; os demais casos seguem os
  # seus próprios caminhos.
  case "$(package_family)" in
    apt)
      # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
      [[ "$(dpkg-deb -f "$file" Package)" == docker-desktop && "$(dpkg-deb -f "$file" Architecture)" == amd64 ]] || return 1
      LC_ALL=C apt-get --simulate --no-remove install "$file" || return 1
      profile_apt_install --no-remove install -y "$file" || return 1 ;;
    dnf)
      # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
      [[ "$(rpm -qp --qf '%{NAME} %{ARCH}' "$file")" == 'docker-desktop x86_64' ]] || return 1
      docker_install_local_rpm "$file" || return 1 ;;
    pacman)
      # Nao desabilitar assinatura nem aceitar substituicoes automaticamente.
      [[ "$(pacman -Qp "$file" | awk '{print $1}')" == docker-desktop ]] || return 1
      # Delega a operação ao gerenciador nativo; preserve as opções de validação e a política de não
      # remoção.
      sudo pacman -U --needed "$file" || return 1 ;;
    *) return 1 ;;
  esac
  docker_desktop_installed || return 1
  if [[ ! -r /dev/kvm || ! -w /dev/kvm ]]; then
    warn "Acesso KVM: sudo usermod -aG kvm $(id -un) e logout/login (se grupo kvm existir)."
  fi
  info "Abra Docker Desktop pelo menu e aceite os termos pessoalmente; o script nao aceita nem inicia por voce."
  info "Contextos separados: docker context use default / docker context use desktop-linux."
)
# Coordena Engine e Desktop de acordo com os extras explicitamente selecionados.
setup_docker() {
  local failures=0
  (setup_docker_engine) || failures=1
  if (( ${WITH_DOCKER_DESKTOP:-0} )); then
    (setup_docker_desktop) || failures=1
  fi
  return "$failures"
}
