#!/usr/bin/env bash
# Instala Mise no HOME, Nix opt-in e SDKs .NET isolados, sem duplicar toolchains já funcionais.
# Install only managers, not toolchains; never use sudo for Mise.
# Localiza Mise no PATH ou no diretório local padrão.
mise_executable() {
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v mise >/dev/null 2>&1; then command -v mise
  elif [[ -x "$HOME/.local/bin/mise" ]]; then printf '%s\n' "$HOME/.local/bin/mise"
  else return 1; fi
}
# Exige que o binário encontrado execute --version com sucesso.
mise_installed() {
  local executable
  executable="$(mise_executable)" && "$executable" --version >/dev/null 2>&1
}
# Procura Nix no PATH e nos perfis padrão de usuário/sistema.
nix_executable() {
  local executable
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v nix >/dev/null 2>&1; then command -v nix; return; fi
  # Percorre os itens disponíveis, usando executable como o elemento corrente de cada iteração.
  for executable in "$HOME/.nix-profile/bin/nix" /nix/var/nix/profiles/default/bin/nix; do
    if [[ -x "$executable" ]]; then printf '%s\n' "$executable"; return 0; fi
  done
  return 1
}
# Confere uma instalação Nix funcional antes de considerar outra.
nix_installed() {
  local executable
  executable="$(nix_executable)" && "$executable" --version >/dev/null 2>&1
}
# Baixa o instalador temporário via HTTPS com falha explícita e tentativas limitadas.
download_manager_installer() {
  # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
  curl --proto '=https' --proto-redir '=https' --tlsv1.2 --fail --show-error --location --retry 2 "$1" -o "$2"
}
# Instala apenas o gerenciador no HOME, sem ativar hooks nem escolher runtimes globais.
setup_mise() (
  if mise_installed; then info "Mise ja instalado; preservado."; return 0; fi
  # Do not overwrite an existing broken executable or symlink.
  if mise_executable >/dev/null || [[ -e "$HOME/.local/bin/mise" || -L "$HOME/.local/bin/mise" ]]; then
    warn "Mise existente nao funciona; repare-o manualmente."; return 1
  fi
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Instalar Mise oficial no HOME, sem instalar runtimes ou alterar o shell?" || return 1
  local tmp
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  tmp="$(mktemp)" || return 1
  # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
  trap 'rm -f -- "$tmp"' EXIT
  download_manager_installer https://mise.run "$tmp" || return 1
  # The official installer verifies its release archive. No forced self-update.
  MISE_INSTALL_PATH="$HOME/.local/bin/mise" MISE_INSTALL_MODIFY_PATH=0 MISE_INSTALL_HELP=0 sh "$tmp" || return 1
  mise_installed || return 1
  info "Mise instalado. Use ~/.local/bin/mise exec <runtime>@<versao> -- <comando>."
)
# Verifica arquitetura suportada e systemd no host para instalação multiusuário.
nix_host_supported() {
  [[ "$(uname -m)" == x86_64 || "$(uname -m)" == aarch64 ]] &&
    [[ "$(ps -p 1 -o comm=)" == systemd ]] && command -v systemctl >/dev/null 2>&1
}
# Instala Nix multiusuário com consentimento e não repara instalações parciais automaticamente.
setup_nix() (
  if nix_installed; then info "Nix ja instalado; preservado."; return 0; fi
  # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
  if nix_executable >/dev/null || [[ -e /nix || -L /nix ]]; then
    warn "Nix anterior/incompleto detectado; nao reinstalamos nem removemos /nix."; return 1
  fi
  nix_host_supported || { warn "Nix requer Linux x86_64/aarch64 com systemd neste modo; use a documentacao oficial."; return 1; }
  # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
  confirm "Instalar Nix multiusuario oficial? Cria /nix, usuarios de build, configuracao de shell e daemon systemd." || return 1
  local tmp
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  tmp="$(mktemp)" || return 1
  # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
  trap 'rm -f -- "$tmp"' EXIT
  download_manager_installer https://channels.nixos.org/nix-latest/nix-installer "$tmp" || return 1
  # Official multi-user setup (sandbox and systemd), never disable SELinux,
  # AppArmor or sandbox to work around a failed installation.
  local -a args=(install --enable-flakes)
  if (( ${PROFILE_AUTOMATIC:-0} || ${YES:-0} )); then args+=(--no-confirm); fi
  sh "$tmp" "${args[@]}" || return 1
  nix_installed || return 1
  info "Nix instalado. Abra novo terminal; use nix shell ou nix develop. Daemon gerenciado pelo Nix."
)

# Reuse a working system/user SDK instead of installing a duplicate.
# The SDK already brings the .NET and ASP.NET Core runtimes.
# Busca SDK major funcional no PATH ou no HOME sem duplicá-lo.
dotnet_user_executable() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local executable major="${1:-10}"
  # Percorre os itens disponíveis, usando executable como o elemento corrente de cada iteração.
  for executable in dotnet "$HOME/.dotnet/dotnet" /usr/bin/dotnet; do
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
    if dotnet_sdk_available "$major" "$executable"; then command -v "$executable"; return 0; fi
  done
  return 1
}
# Retorna sucesso se o SDK e runtimes major requeridos já estiverem disponíveis.
dotnet_user_installed() { dotnet_user_executable "${1:-10}" >/dev/null; }
# Instala SDK no HOME, protege links/hosts existentes e cria lançador somente se necessário.
setup_dotnet_user() (
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local major="${1:-10}" sdk_dir="$HOME/.dotnet" launcher="$HOME/.local/bin/dotnet" executable
  # Seleciona a implementação aplicável ao valor de "$major"; os demais casos seguem os seus
  # próprios caminhos.
  case "$major" in 10|11) ;; *) return 2 ;; esac
  if executable="$(dotnet_user_executable "$major")"; then
    info "SDK .NET $major e runtimes ja disponiveis em $executable; preservados."
  else
    # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
    if [[ -L "$sdk_dir" || -L "$sdk_dir/dotnet" || ( -e "$sdk_dir" && ! -d "$sdk_dir" ) ]]; then
      warn "Diretorio .NET personalizado; preservado. Instale o SDK no HOME manualmente."; return 1
    fi
    # Solicita autorização no modo apropriado antes de prosseguir com a alteração.
    confirm "Instalar SDK .NET $major oficial no HOME (inclui runtimes .NET e ASP.NET Core)?" || return 1
    local tmp
    # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
    tmp="$(mktemp)" || return 1
    # Registra tratamento de saída/limpeza do recurso temporário ou recuperação da operação.
    trap 'rm -f -- "$tmp"' EXIT
    download_manager_installer https://dot.net/v1/dotnet-install.sh "$tmp" || return 1
    # Protect newer or unrecognized existing shared hosts; a known older
    # SDK can safely receive the new host alongside its versioned files.
    local -a args=(--channel "$major.0" --quality GA --install-dir "$sdk_dir" --no-path)
    # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
    if [[ -e "$sdk_dir/dotnet" ]]; then
      local versions
      if ! versions="$("$sdk_dir/dotnet" --list-sdks 2>/dev/null)" ||
         [[ -z "$versions" ]] || awk -v major="$major" 'BEGIN{newer=0} /^[0-9]+\./{split($1,v,"."); if (v[1]>major) newer=1} END{exit !newer}' <<< "$versions"; then
        args+=(--skip-non-versioned-files)
      fi
    fi
    bash "$tmp" "${args[@]}" || return 1
    dotnet_sdk_available "$major" "$sdk_dir/dotnet" || {
      warn "SDK/runtimes .NET $major nao verificados; confira dependencias nativas da distro."; return 1
    }
    executable="$sdk_dir/dotnet"
  fi
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if [[ "$executable" == "$sdk_dir/dotnet" ]] && ! command -v dotnet >/dev/null 2>&1 &&
     [[ ! -e "$launcher" && ! -L "$launcher" ]]; then
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p "$HOME/.local/bin" || return 1
    # Cria o link para o executável/recurso selecionado; não altere o destino sem considerar
    # instalações existentes.
    ln -s "$executable" "$launcher" || return 1
  fi
  info "SDK .NET: $executable. Se necessario, configure DOTNET_ROOT e PATH somente para a sessao de trabalho."
)
