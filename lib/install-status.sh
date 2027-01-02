#!/usr/bin/env bash
# Calcula o inventário por perfil e extras, verifica presença de componentes e grava estados de
# instalação.
# Registro local de instalacao. Nao equivale a um perfil visual KDE.
# O inventario confirma pacotes presentes; o registro confirma execucao bem-sucedida
# do instalador. Instalações anteriores sem registro nao sao inferidas.
# Retorna a pasta de estado dos perfis respeitando XDG_STATE_HOME.
install_status_root() {
  printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/perfis-instalacao"
}
# Gera o inventário esperado do perfil, desktop e módulos selecionados.
install_status_packages() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local profile="$1" extras="${2:-none}"
  printf '%s\n' fonts-firacode fonts-jetbrains-mono fonts-inter flatpak
  flatpak_store_packages
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" dotnet; then printf '%s\n' dotnet-sdk-10.0 dotnet-runtime-10.0 aspnetcore-runtime-10.0; fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" native-stack; then php_dev_packages; fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" system-tools; then system_tools_packages "$extras"; fi
  if profile_has "$extras" windows-apps; then windows_compat_packages; fi
  developer_packages "$extras"
}
# Resolve os grupos extras presentes no perfil observado.
install_status_extras() {
  # Os extras so sao necessarios se o usuario os solicitou.
  local flags="${1:-none}"
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$flags" == "none" || -z "$flags" ]] && return 0
  # Seleciona a implementação aplicável ao valor de ",$flags,"; os demais casos seguem os seus
  # próprios caminhos.
  case ",$flags," in *,node,*) printf '%s\n' nodejs npm ;; esac
  # Seleciona a implementação aplicável ao valor de ",$flags,"; os demais casos seguem os seus
  # próprios caminhos.
  case ",$flags," in *,vscode,*) printf '%s\n' code ;; esac
  # Seleciona a implementação aplicável ao valor de ",$flags,"; os demais casos seguem os seus
  # próprios caminhos.
  case ",$flags," in *,chrome,*) printf '%s\n' google-chrome-stable ;; esac
  # Seleciona a implementação aplicável ao valor de ",$flags,"; os demais casos seguem os seus
  # próprios caminhos.
  case ",$flags," in *,edge,*) printf '%s\n' microsoft-edge-stable ;; esac
}
# Serializa as flags solicitadas em uma lista estável para plano, execução e inventário.
install_status_requested_extras() {
  local extras=() item
  # Percorre os itens disponíveis, usando item como o elemento corrente de cada iteração.
  for item in node docker vscode vscode-flatpak rider theia dotnet dotnet11 nix native-stack ai virtualbox system-tools windows-apps windows-games whatsie warp downloader-studio all-tools; do
    local name="WITH_${item^^}"
    name="${name//-/_}"
    if [[ "${!name:-0}" == 1 ]]; then extras+=("$item"); fi
  done
  if (( ${WITH_DOCKER_DESKTOP:-0} )); then extras+=(docker-desktop); fi
  if (( ${WITH_CHROME:-0} )); then extras+=(chrome-flatpak); fi
  if (( ${WITH_EDGE:-0} )); then extras+=(edge-flatpak); fi
  if (( ${WITH_FIREFOX:-0} )); then extras+=(firefox-flatpak); fi
  # Materializa o novo extra nos registros atuais sem mudar o inventário de all-tools antigo.
  if (( ${WITH_ALL_TOOLS:-0} && ! ${WITH_THEIA:-0} )) && [[ "${DESKTOP_KIND:-other}" != other && "$(uname -m)" == x86_64 ]]; then
    extras+=(theia)
  fi
  # Materializa apenas no novo registro; all-tools e legacy-v1 antigos não exigem Bottles.
  if (( ${WITH_ALL_TOOLS:-0} && ! ${WITH_WINDOWS_APPS:-0} )) && windows_compat_supported; then
    extras+=(windows-apps)
  fi
  # So materializa Studio em novas execucoes, sem alterar registros antigos.
  if (( ${WITH_ALL_TOOLS:-0} && ! ${WITH_DOWNLOADER_STUDIO:-0} )) && studio_backend >/dev/null; then
    extras+=(downloader-studio)
  fi
  # Registros antigos continuam verificando CPU-X nativo.
  if (( ${WITH_SYSTEM_TOOLS:-0} || ${WITH_ALL_TOOLS:-0} )); then extras+=(system-tools-flatpak); fi
  # DBeaver entra em novas execucoes all-tools com desktop, nunca nos registros legados.
  if (( ${WITH_DBEAVER:-0} )) || { (( ${WITH_ALL_TOOLS:-0} )) && [[ "${DESKTOP_KIND:-other}" != other ]]; }; then
    extras+=(dbeaver)
  fi
  # Materializa ONLYOFFICE somente em registros novos (all-tools com desktop).
  if (( ${WITH_ONLYOFFICE:-0} )) || { (( ${WITH_ALL_TOOLS:-0} )) && [[ "${DESKTOP_KIND:-other}" != other ]]; }; then
    extras+=(onlyoffice)
  fi
  if (( ${#extras[@]} )); then
    local IFS=,
    printf '%s\n' "${extras[*]}"
  else printf '%s\n' none; fi
}
# Compara os componentes esperados com o sistema real e preenche totais e ausências.
install_status_check() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local profile="$1" extras="${2:-none}" pkg raw
  [[ "$profile" == dev ]] || return 2
  local -A seen=()
  INSTALL_STATUS_TOTAL=0
  INSTALL_STATUS_PRESENT=0
  INSTALL_STATUS_MISSING=""
  # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
  while IFS= read -r pkg; do
    [[ -n "$pkg" && -z "${seen[$pkg]+x}" ]] || continue
    raw="$pkg"
    pkg="$(package_resolve "$raw")"
    [[ -z "${seen[$pkg]+x}" ]] || continue
    seen["$pkg"]=1
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    # Confere se a dependência/componente já existe antes de escolher a próxima ação.
    if has_package "$raw"; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      if [[ -n "$INSTALL_STATUS_MISSING" ]]; then INSTALL_STATUS_MISSING+=","; fi
      INSTALL_STATUS_MISSING+="$pkg"
    fi
  done < <(
    install_status_packages "$profile" "$extras"
    install_status_extras "$extras"
  )
  local app_id
  while IFS= read -r app_id; do
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if flatpak_app_installed "$app_id"; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}$app_id"
    fi
  done < <(profile_flatpak_ids "$extras")
  if profile_has "$extras" downloader-studio; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if studio_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}video-downloader-studio"; fi
  fi
  if profile_has "$extras" warp; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if warp_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}cloudflare-warp"; fi
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" virtualbox; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if virtualbox_installed && virtualbox_driver_available; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}virtualbox"
    fi
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" docker; then
    local docker_check
    # Percorre os itens disponíveis, usando docker_check como o elemento corrente de cada iteração.
    for docker_check in engine compose buildx; do
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if "docker_${docker_check}_installed"; then
        INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
      else
        INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}docker-$docker_check"
      fi
    done
    if [[ ",$extras," == *,docker-desktop,* ]]; then
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if docker_desktop_installed; then
        INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
      else
        INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}docker-desktop"
      fi
    fi
  fi
  INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
  if (
    set +u
    # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de
    # login.
    export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
    # Define o ambiente desta execução para localizar as ferramentas sem depender do shell de
    # login.
    export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
    [[ -s "$NVM_DIR/nvm.sh" ]] &&
      # Carrega funções/variáveis do módulo indicado no Bash desta execução.
      source "$NVM_DIR/nvm.sh" --no-use &&
      nvm use default >/dev/null 2>&1 &&
      [[ "$(command -v node)" == "$NVM_DIR/"* ]] &&
      node --version >/dev/null && npm --version >/dev/null
  ); then
    INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
  else
    INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}nvm-node-npm"
  fi
  # O marcador Zsh so existe em novos registros Dev; nao exige configuracao de registros legados.
  if profile_has "$extras" zsh; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if zsh_configured; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}zsh-path"; fi
  fi
  # Version 1 records predate Mise; checking them must not invent a new requirement.
  if [[ ",$extras," != *,legacy-v1,* ]]; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if mise_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}mise"; fi
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if ! profile_has "$extras" dotnet; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if dotnet_user_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}dotnet-sdk-user-10"; fi
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" dotnet11; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if dotnet_user_installed 11; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}dotnet-sdk-user-11"; fi
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" nix; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if nix_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}nix"; fi
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" rider; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if rider_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}rider"; fi
  fi
  if profile_has "$extras" theia; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if theia_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}theia"; fi
  fi
  if profile_has "$extras" vscode; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if vscode_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}code"; fi
  fi
  # Verifica apps Flatpak explicitamente solicitados, em qualquer escopo, sem executá-los.
  if profile_has "$extras" windows-apps || profile_has "$extras" windows-games; then
    local app_id
    while IFS= read -r app_id; do
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if windows_compat_flatpak_installed "$app_id"; then
        INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
      else
        INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}$app_id"
      fi
    done < <(windows_compat_flatpak_ids "$extras")
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if [[ "${DESKTOP_KIND:-other}" != other ]] && profile_has "$extras" whatsie; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if whatsie_installed; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}whatsie-flatpak"
    fi
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if [[ "${DESKTOP_KIND:-other}" != other ]] && profile_has "$extras" ai; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if obsidian_installed; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}obsidian-flatpak"
    fi
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if lm_studio_installed; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}lm-studio"
    fi
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" ai; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if desktop_commander_installed; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}desktop-commander"
    fi
    # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
    if [[ "${DESKTOP_KIND:-other}" != other ]]; then
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if claude_desktop_installed; then
        INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
      else
        INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}claude-desktop"
      fi
    fi
    local executable
    local -a executables=(claude codex openclaude opencode gemini agy)
    # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
    if [[ "${DESKTOP_KIND:-other}" != other ]]; then
      executables+=(chatgpt)
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+2))
      if eclipse_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}eclipse"; fi
      if google_ide_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}antigravity-ide"; fi
    fi
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if google_sdk_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}google-python-sdks"; fi
    # Percorre os itens disponíveis, usando executable como o elemento corrente de cada iteração.
    for executable in "${executables[@]}"; do
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if [[ "$executable" == openclaude ]] && openclaude_legacy_npm; then
        INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}openclaude-legacy-npm"
        continue
      fi
      if { [[ "$executable" == code ]] && vscode_installed; } || { [[ "$executable" != code ]] && dev_ai_command_exists "$executable"; }; then
        INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
      else
        INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}$executable"
      fi
    done
  fi
  # Só entra neste ramo quando o backend ou a sessão satisfaz os requisitos.
  if [[ "${DESKTOP_KIND:-other}" == cinnamon ]] && cinnamon_session_ok; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if bash "$PROJECT_ROOT/scripts/atalhos-windows-cinnamon.sh" --verify >/dev/null 2>&1; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}atalhos-cinnamon"
    fi
    if bash "$PROJECT_ROOT/scripts/gestos-touchpad-cinnamon.sh" --supported >/dev/null 2>&1; then
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if bash "$PROJECT_ROOT/scripts/gestos-touchpad-cinnamon.sh" --verify >/dev/null 2>&1; then
        INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
      else
        INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}gestos-touchpad-cinnamon"
      fi
    fi
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" dotnet; then
  INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
  if dotnet10_available; then
    INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
  else
    INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}dotnet10-executaveis"
  fi
  fi
  # Restringe a etapa ao perfil ou módulo explicitamente selecionado.
  if profile_has "$extras" native-stack; then
  local php_missing count=0
  # Percorre registros linha por linha sem dividir caminhos ou valores por espaços.
  while IFS= read -r php_missing; do
    [[ -n "$php_missing" ]] || continue
    count=$((count+1))
    INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}$php_missing"
  done < <(php_dev_missing)
  if (( count == 0 )); then
    INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
  fi
  INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
  fi
  [[ -z "$INSTALL_STATUS_MISSING" ]]
}
# Lê uma chave do registro sem executar seu conteúdo como código.
install_status_read() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local path="$1" field="$2"
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -f "$path" && ! -L "$path" ]] || return 0
  # Nunca execute ("source") os dados de estado.
  sed -n "s/^$field=//p" "$path" | head -1
}
# Persiste o resultado da etapa e seus extras no arquivo de estado.
install_status_write() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local profile="$1" state="$2" extras="${3:-none}" origin="${4:-instalador}" details="${5:-}"
  local root file temp
  # Seleciona a implementação aplicável ao valor de "$profile"; os demais casos seguem os seus
  # próprios caminhos.
  [[ "$profile" == dev ]] || return 2
  # Seleciona a implementação aplicável ao valor de "$state"; os demais casos seguem os seus
  # próprios caminhos.
  case "$state" in concluido|parcial|falhou) ;; *) return 2 ;; esac
  root="$(install_status_root)"
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p -m 700 "$root" || return 1
  # Define as permissões/identidade do recurso conforme a finalidade da etapa.
  chmod 700 "$root" || return 1
  file="$root/$profile.state"
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  temp="$(mktemp "$root/.status-$profile-XXXXXXXX")" || return 1
  {
    printf 'version=2\n'
    printf 'profile=%s\n' "$profile"
    printf 'status=%s\n' "$state"
    printf 'date=%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    printf 'distro=%s\n' "${DISTRO_ID:-unknown}"
    printf 'distro_version=%s\n' "${DISTRO_VERSION:-unknown}"
    printf 'extras=%s\n' "$extras"
    printf 'origin=%s\n' "$origin"
    printf 'missing=%s\n' "$details"
  } > "$temp" || { rm -f "$temp"; return 1; }
  # Define as permissões/identidade do recurso conforme a finalidade da etapa.
  chmod 600 "$temp" || { rm -f "$temp"; return 1; }
  # Move ou substitui o recurso no destino definido depois das verificações anteriores.
  mv -f -- "$temp" "$file"
}
# Mostra perfis registrados e verifica os pacotes atualmente presentes.
install_status_display() {
  local name display_name file saved origin extras missing result total present
  local root="$(install_status_root)"
  printf '%-15s %-16s %-14s %-16s %s\n' 'PERFIL' 'REGISTRO' 'PACOTES' 'ORIGEM' 'DETALHES'
  # Percorre os itens disponíveis, usando name como o elemento corrente de cada iteração.
  for name in dev; do
    display_name="$name"
    [[ "$name" != dev ]] || display_name=dev-fullstack
    file="$root/$name.state"
    saved="$(install_status_read "$file" status)"
    origin="$(install_status_read "$file" origin)"
    extras="$(profile_record_extras "$file")"
    [[ -n "$extras" ]] || extras=none
    if install_status_check "$name" "$extras"; then
      result="ok"
    else
      result="incompleto"
    fi
    present="$INSTALL_STATUS_PRESENT"
    total="$INSTALL_STATUS_TOTAL"
    missing="$INSTALL_STATUS_MISSING"
    if [[ -z "$saved" ]]; then
      saved="sem registro"
      origin="-"
    elif [[ "$saved" == concluido && "$result" != ok ]]; then
      saved="desatualizado"
    fi
    printf '%-15s %-16s %2s/%-10s %-16s %s\n' \
      "$display_name" "$saved" "$present" "$total" "${origin:--}" \
      "${missing:-pacotes verificados}"
  done
  printf '\nOs registros representam execucoes do instalador, nao perfis visuais.\n'
  printf 'Sem registro = nenhuma conclusao comprovada pelo rastreador (mesmo se pacotes existirem).\n'
}
# Executa a auditoria de um perfil sem instalar ou alterar configurações.
install_status_verify() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local profile="$1" extras="${2:-none}" display_name="$1"
  [[ "$display_name" != dev ]] || display_name=dev-fullstack
  # Seleciona a implementação aplicável ao valor de "$profile"; os demais casos seguem os seus
  # próprios caminhos.
  [[ "$profile" == dev ]] || return 2
  if install_status_check "$profile" "$extras"; then
    printf '[OK] %s: %s/%s pacotes presentes; executaveis basicos verificados.\n' \
      "$display_name" "$INSTALL_STATUS_PRESENT" "$INSTALL_STATUS_TOTAL"
  else
    printf '[INCOMPLETO] %s: %s/%s pacotes presentes.\n' \
      "$display_name" "$INSTALL_STATUS_PRESENT" "$INSTALL_STATUS_TOTAL"
    printf 'Ausentes: %s\n' "$INSTALL_STATUS_MISSING"
    return 1
  fi
}
