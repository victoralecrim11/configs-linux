#!/usr/bin/env bash
# WARP oficial: módulo independente de rede, opt-in. Não registra nem conecta contas.
warp_apt_suite() {
  local suite=""
  case "${DISTRO_BACKEND:-}" in
    debian) suite="${DISTRO_CODENAME:-}"
      [[ -n "$suite" ]] || case "${DISTRO_VERSION:-}" in 12|12.*) suite=bookworm ;; 13|13.*) suite=trixie ;; esac ;;
    ubuntu) suite="${DISTRO_CODENAME:-}"
      [[ -n "$suite" ]] || case "${DISTRO_VERSION:-}" in 22.04|22.04.*) suite=jammy ;; 24.04|24.04.*) suite=noble ;; 26.04|26.04.*) suite=resolute ;; esac ;;
    mint) suite="${DISTRO_UBUNTU_CODENAME:-}"
      [[ -n "$suite" ]] || case "${DISTRO_VERSION:-}" in 21|21.*) suite=jammy ;; 22|22.*) suite=noble ;; esac ;;
    lmde) case "${DISTRO_VERSION:-}" in 6|6.*) suite=bookworm ;; 7|7.*) suite=trixie ;; esac ;;
  esac
  case "$suite" in bookworm|trixie|jammy|noble|resolute) printf '%s\n' "$suite" ;; *) return 1 ;; esac
}
warp_backend() {
  case "${1:-$(uname -m)}" in x86_64|aarch64|arm64) ;; *) return 1 ;; esac
  case "${DISTRO_BACKEND:-}" in
    debian|ubuntu|mint|lmde) warp_apt_suite >/dev/null && echo apt ;;
    fedora) case "${DISTRO_VERSION:-}" in 43|43.*|44|44.*) echo dnf ;; *) return 1 ;; esac ;;
    dnf) if [[ "${DISTRO_ID:-}" == rhel ]]; then
      case "${DISTRO_VERSION:-}" in 9|9.*|10|10.*) echo dnf ;; *) return 1 ;; esac
      else return 1; fi ;;
    *) return 1 ;;
  esac
}
warp_installed() {
  package_native_installed cloudflare-warp && command -v warp-cli >/dev/null 2>&1
}
warp_plan() {
  local backend
  if backend="$(warp_backend)"; then
    if [[ "$backend" == apt ]]; then
      info "Cloudflare WARP: repositorio oficial APT GA ($(warp_apt_suite)), chave dedicada Signed-By."
    else
      info "Cloudflare WARP: repositorio oficial DNF GA com verificacao GPG; RHEL requer EPEL ja configurado."
    fi
    info "WARP: sem cadastro/conexao automaticos; instalacao nova com inicio manual; instalacoes existentes preservadas."
  else
    warn "Cloudflare WARP: distro/arquitetura sem repositorio oficial suportado pelo modulo; nao instalar."
  fi
}
warp_fetch() {
  curl --proto '=https' --proto-redir '=https' --fail --show-error --location --retry 2 --connect-timeout 20 "$1" -o "$2"
}
warp_apt_repo() (
  local suite arch work source_file=/etc/apt/sources.list.d/configs-linux-warp.sources key=/etc/apt/keyrings/configs-linux-warp.gpg
  suite="$(warp_apt_suite)" || return 1
  arch="$(dpkg --print-architecture)" || return 1
  [[ "$arch" == amd64 || "$arch" == arm64 ]] || return 1
  # Reaproveita fonte Cloudflare configurada, sem trocar chaves ou canal do usuário.
  if sudo grep -Rqs 'pkg.cloudflareclient.com' /etc/apt/sources.list.d/ /etc/apt/sources.list 2>/dev/null; then
    info "Repositorio Cloudflare existente; preservado."
    return 0
  fi
  [[ ! -e "$source_file" && ! -L "$source_file" && ! -e "$key" && ! -L "$key" ]] || { warn "WARP: fonte/chave existente; preservada."; return 1; }
  work="$(mktemp -d)" || return 1
  trap 'rm -rf -- "$work"' EXIT
  warp_fetch https://pkg.cloudflareclient.com/pubkey.gpg "$work/pubkey" || return 1
  # A chave publicada no endpoint HTTPS oficial fica limitada a esta fonte APT.
  mkdir -m 0700 "$work/gnupg" || return 1
  gpg --homedir "$work/gnupg" --batch --dearmor -o "$work/key.gpg" "$work/pubkey" || return 1
  gpg --homedir "$work/gnupg" --batch --show-keys "$work/key.gpg" >/dev/null || return 1
  printf 'Types: deb\nURIs: https://pkg.cloudflareclient.com/\nSuites: %s\nComponents: main\nArchitectures: %s\nSigned-By: %s\n' "$suite" "$arch" "$key" > "$work/source"
  sudo install -d -m 0755 /etc/apt/keyrings || return 1
  sudo install -m 0644 "$work/key.gpg" "$key" || return 1
  sudo install -m 0644 "$work/source" "$source_file" || { sudo rm -f -- "$key"; return 1; }
  if ! sudo apt-get -o APT::Update::Error-Mode=any update; then
    sudo rm -f -- "$source_file" "$key"
    warn "WARP: indice assinado indisponivel; fonte nova retirada."
    return 1
  fi
)
warp_dnf_repo() (
  local work repo=/etc/yum.repos.d/configs-linux-warp.repo
  if sudo grep -Rqs 'pkg.cloudflareclient.com' /etc/yum.repos.d/ 2>/dev/null; then
    info "Repositorio Cloudflare existente; preservado."
    return 0
  fi
  [[ ! -e "$repo" && ! -L "$repo" ]] || return 1
  work="$(mktemp -d)" || return 1
  trap 'rm -rf -- "$work"' EXIT
  warp_fetch https://pkg.cloudflareclient.com/cloudflare-warp-ascii.repo "$work/repo" || return 1
  # Recusa configuração que desabilita a validação de pacotes/TLS ou aponte para beta.
  grep -Eq '^[[:space:]]*gpgcheck[[:space:]]*=[[:space:]]*1[[:space:]]*$' "$work/repo" &&
    grep -Eq '^[[:space:]]*baseurl[[:space:]]*=[[:space:]]*https://pkg\.cloudflareclient\.com/rpm(/[^[:space:]]*)?[[:space:]]*$' "$work/repo" &&
    grep -Eq '^[[:space:]]*gpgkey[[:space:]]*=[[:space:]]*https://pkg\.cloudflareclient\.com/[^[:space:]]+[[:space:]]*$' "$work/repo" &&
    ! grep -Eiq '^[[:space:]]*(sslverify|gpgcheck)[[:space:]]*=[[:space:]]*(0|false|no)[[:space:]]*$' "$work/repo" ||
    { warn "WARP: repositorio RPM oficial com formato inesperado; nada alterado."; return 1; }
  sudo install -m 0644 "$work/repo" "$repo" || return 1
  if ! sudo dnf -q makecache --refresh; then
    sudo rm -f -- "$repo"
    warn "WARP: indice DNF indisponivel; fonte nova retirada."
    return 1
  fi
)
# Apenas entradas do próprio warp-taskbar fornecidas pelo sistema; não edita atalhos do usuário.
warp_manual_login() {
  local entry target dir="${XDG_CONFIG_HOME:-$HOME/.config}/autostart"
  for entry in /etc/xdg/autostart/*.desktop; do
    [[ -f "$entry" ]] || continue
    grep -Eq '^Exec=(/usr/bin/|/bin/)?warp-taskbar([[:space:]]|$)' "$entry" || continue
    target="$dir/${entry##*/}"
    [[ ! -e "$target" && ! -L "$target" ]] || continue
    mkdir -p "$dir" || return 1
    (set -o noclobber; printf '[Desktop Entry]\nType=Application\nName=Cloudflare WARP (inicio manual)\nHidden=true\n' > "$target") || return 1
  done
}
warp_systemd_ready() { [[ -d /run/systemd/system ]] && command -v systemctl >/dev/null; }
setup_warp() (
  local backend
  if warp_installed; then info "Cloudflare WARP ja instalado; conexao e servicos preservados."; return 0; fi
  # Mesh é incompatível no mesmo host: nunca troca pacote ou registro automaticamente.
  if package_native_installed cloudflare-mesh || command -v warp-cli >/dev/null 2>&1; then
    warn "Cloudflare Mesh/WARP existente sem pacote esperado; preservado."
    return 1
  fi
  backend="$(warp_backend)" || { warp_plan; return 1; }
  warp_systemd_ready || { warn "WARP requer systemd ativo."; return 1; }
  confirm "Instalar Cloudflare WARP oficial (adiciona repositorio; nao conecta)?" || return 1
  # Configuração antiga ou inscrição preexistente não deve ser interrompida pela política manual.
  local prior_state=0
  if sudo test -e /var/lib/cloudflare-warp; then prior_state=1; fi
  if [[ "$backend" == apt ]]; then
    package_install_safe "Ferramentas assinatura WARP" curl ca-certificates gnupg || return 1
  else
    package_install_safe "Ferramentas assinatura WARP" curl ca-certificates || return 1
  fi
  case "$backend" in
    apt) warp_apt_repo || return 1; APT_UPDATED=0 ;;
    dnf) warp_dnf_repo || return 1 ;;
  esac
  package_install_safe "Cloudflare WARP" cloudflare-warp || return 1
  warp_installed || { warn "WARP: pacote ou CLI indisponivel."; return 1; }
  if (( !prior_state )); then
    # O postinst do fabricante pode iniciar o serviço; em instalação realmente nova,
    # desligamos apenas esse daemon. Não toca em instalações/inscrições preexistentes.
    sudo systemctl disable --now warp-svc.service || { warn "WARP instalado; revise o inicio do daemon manualmente."; return 1; }
    warp_manual_login || { warn "WARP instalado; revise o autostart da interface."; return 1; }
  else
    warn "WARP: estado anterior detectado; servico e autostart preservados."
  fi
  info "WARP instalado. Inicie manualmente: sudo systemctl start warp-svc.service"
  info "Use warp-cli status; cadastre/conecte somente quando desejar."
)
