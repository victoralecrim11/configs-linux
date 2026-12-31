#!/usr/bin/env bash
# Instala o Studio do proprio projeto pelo repositorio nativo assinado.
# Nao executa scripts remotos, nao abre o aplicativo nem configura navegador/OAuth.
STUDIO_REPO_URL=https://victoralecrim11.github.io/video-downloader-studio
STUDIO_KEY_FINGERPRINT=A082E68B63055EDF5AAA062957FFA837E15AB2FA

studio_backend() {
  [[ "${1:-$(uname -m)}" == x86_64 ]] || return 1
  [[ "${DESKTOP_KIND:-other}" != other ]] || return 1
  case "${DISTRO_BACKEND:-}" in
    debian) [[ "${DISTRO_VERSION:-}" == 13 || "${DISTRO_VERSION:-}" == 13.* ]] && echo apt ;;
    lmde) [[ "${DISTRO_VERSION:-}" == 7 || "${DISTRO_VERSION:-}" == 7.* ]] && echo apt ;;
    ubuntu) case "${DISTRO_VERSION:-}" in 24.04|24.04.*|26.04|26.04.*) echo apt ;; *) return 1 ;; esac ;;
    mint) case "${DISTRO_VERSION:-}" in 22|22.*|27|27.*) echo apt ;; *) return 1 ;; esac ;;
    cachyos|pacman) echo pacman ;;
    fedora) [[ "${DISTRO_VERSION:-}" == 44 || "${DISTRO_VERSION:-}" == 44.* ]] && echo dnf ;;
    *) return 1 ;;
  esac
}

studio_installed() {
  package_native_installed video-downloader-studio && command -v video-downloader-studio >/dev/null 2>&1
}

studio_plan() {
  local backend
  if backend="$(studio_backend)"; then
    info "Video Downloader Studio: repositorio assinado do projeto ($backend, x86_64), fingerprint fixado."
    info "Studio: preserva instalacao existente; sem login, autostart ou extensao; motores externos pelo app."
  else
    warn "Video Downloader Studio: sem repositorio suportado para este desktop/distro/arquitetura."
  fi
}

studio_verify_key() {
  local key="$1" home="$2" fingerprint
  fingerprint="$(gpg --homedir "$home" --batch --with-colons --show-keys "$key" |
    awk -F: '$1=="pub"{p=1} $1=="fpr"&&p{print $10;p=0}')" || return 1
  [[ "$fingerprint" == "$STUDIO_KEY_FINGERPRINT" ]]
}

# Cria um arquivo novo, nunca sobrescreve configuração existente.
studio_publish_new() {
  local source="$1" dest="$2"
  [[ ! -e "$dest" && ! -L "$dest" ]] || return 1
  sudo install -m 0644 "$source" "$dest"
}

setup_downloader_studio() (
  local backend work source key
  if studio_installed; then info "Video Downloader Studio ja instalado; preservado."; return 0; fi
  if command -v course-downloader-studio >/dev/null 2>&1; then
    warn "Studio legado encontrado; atualize pelo repositorio oficial para preservar a migracao."; return 1
  fi
  backend="$(studio_backend)" || { studio_plan; return 1; }
  confirm "Configurar repositorio assinado do Video Downloader Studio e instalar o pacote?" || return 1
  package_install_optional "Studio: requisitos de assinatura" curl ca-certificates gnupg
  command -v gpg >/dev/null && command -v curl >/dev/null || return 1
  work="$(mktemp -d)" || return 1
  trap 'rm -rf -- "$work"' EXIT
  mkdir -m 700 "$work/gnupg" || return 1
  curl --fail --show-error --location --proto '=https' --proto-redir '=https' --retry 2 --connect-timeout 20 "$STUDIO_REPO_URL/studio.asc" -o "$work/studio.asc" || return 1
  studio_verify_key "$work/studio.asc" "$work/gnupg" || { warn "Studio: fingerprint da chave incorreto."; return 1; }
  case "$backend" in
    apt)
      source=/etc/apt/sources.list.d/video-downloader-studio.sources
      key=/etc/apt/keyrings/video-downloader-studio.gpg
      if sudo grep -Rqs 'victoralecrim11.github.io/video-downloader-studio' /etc/apt/sources.list.d /etc/apt/sources.list 2>/dev/null; then
        warn "Studio: repositorio existente preservado; revise a assinatura e atualize pelo gerenciador antes de repetir."
        return 1
      fi
      [[ ! -e "$source" && ! -L "$source" && ! -e "$key" && ! -L "$key" ]] || return 1
      gpg --homedir "$work/gnupg" --batch --dearmor -o "$work/studio.gpg" "$work/studio.asc" || return 1
      printf 'Types: deb\nURIs: %s/apt\nSuites: ./\nArchitectures: amd64\nSigned-By: %s\n' "$STUDIO_REPO_URL" "$key" > "$work/source"
      sudo install -d -m 0755 /etc/apt/keyrings || return 1
      studio_publish_new "$work/studio.gpg" "$key" || return 1
      studio_publish_new "$work/source" "$source" || { sudo rm -f -- "$key"; return 1; }
      if ! sudo apt-get -o APT::Update::Error-Mode=any update; then
        sudo rm -f -- "$source" "$key"; return 1
      fi
      APT_UPDATED=1
      package_install_safe "Video Downloader Studio" video-downloader-studio || return 1 ;;
    pacman)
      # Usa chave verificada e upgrade completo; nunca -Sy isolado.
      if grep -Eq '^\[video-downloader-studio\][[:space:]]*$' /etc/pacman.conf; then
        warn "Studio: stanza Pacman existente preservada; revise-a e instale pelo gerenciador."; return 1
      fi
      sudo pacman-key --add "$work/studio.asc" || return 1
      sudo pacman-key --lsign-key "$STUDIO_KEY_FINGERPRINT" || return 1
      printf '\n[video-downloader-studio]\nSigLevel = Required TrustedOnly\nServer = %s/arch/$arch\n' "$STUDIO_REPO_URL" | sudo tee -a /etc/pacman.conf >/dev/null || return 1
      sudo pacman -Syu --needed video-downloader-studio || return 1 ;;
    dnf)
      source=/etc/yum.repos.d/video-downloader-studio.repo
      key=/etc/pki/rpm-gpg/RPM-GPG-KEY-video-downloader-studio
      if sudo grep -Rqs 'victoralecrim11.github.io/video-downloader-studio' /etc/yum.repos.d 2>/dev/null; then
        warn "Studio: repositorio DNF existente preservado; revise-o e instale pelo gerenciador."; return 1
      fi
      [[ ! -e "$source" && ! -L "$source" && ! -e "$key" && ! -L "$key" ]] || return 1
      printf '[video-downloader-studio]\nname=Video Downloader Studio\nbaseurl=%s/fedora/$basearch\nenabled=1\ngpgcheck=1\nrepo_gpgcheck=1\ngpgkey=file://%s\n' "$STUDIO_REPO_URL" "$key" > "$work/source"
      sudo install -d -m 0755 /etc/pki/rpm-gpg || return 1
      studio_publish_new "$work/studio.asc" "$key" || return 1
      studio_publish_new "$work/source" "$source" || { sudo rm -f -- "$key"; return 1; }
      if ! sudo dnf --refresh makecache; then sudo rm -f -- "$source" "$key"; return 1; fi
      package_install_safe "Video Downloader Studio" video-downloader-studio || return 1 ;;
  esac
  studio_installed
)
