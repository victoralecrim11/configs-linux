#!/usr/bin/env bash
# Registro local de instalacao. Nao equivale a um perfil visual KDE.
# O inventario confirma pacotes presentes; o registro confirma execucao bem-sucedida
# do instalador. Instalações anteriores sem registro nao sao inferidas.
install_status_root() {
  printf '%s\n' "${XDG_STATE_HOME:-$HOME/.local/state}/linux-hybrid-v2/perfis-instalacao"
}
install_status_packages() {
  local profile="$1" extras="${2:-none}"
  printf '%s\n' fonts-firacode fonts-jetbrains-mono fonts-inter flatpak
  flatpak_store_packages
  if profile_has "$extras" dotnet; then printf '%s\n' dotnet-sdk-10.0 dotnet-runtime-10.0 aspnetcore-runtime-10.0; fi
  if profile_has "$extras" native-stack; then php_dev_packages; fi
  if profile_has "$extras" system-tools; then system_tools_packages; fi
  if [[ "$profile" == dev || "$profile" == full ]]; then developer_packages "$extras"; fi
  if [[ "$profile" == premium || "$profile" == full ]]; then
    case "${DESKTOP_KIND:-other}" in
      cinnamon) printf '%s\n' plank papirus-icon-theme dconf-cli python3 curl ca-certificates ;;
      kde) printf '%s\n' papirus-icon-theme fonts-firacode btop fastfetch librsvg2-bin curl ca-certificates krema ;;
    esac
  fi
}
install_status_extras() {
  # Os extras so sao necessarios se o usuario os solicitou.
  local flags="${1:-none}"
  [[ "$flags" == "none" || -z "$flags" ]] && return 0
  case ",$flags," in *,node,*) printf '%s\n' nodejs npm ;; esac
  case ",$flags," in *,vscode,*) printf '%s\n' code ;; esac
  case ",$flags," in *,chrome,*) printf '%s\n' google-chrome-stable ;; esac
  case ",$flags," in *,edge,*) printf '%s\n' microsoft-edge-stable ;; esac
}
install_status_requested_extras() {
  local extras=() item
  for item in node docker vscode chrome edge dotnet dotnet11 nix native-stack ai virtualbox system-tools whatsie all-tools; do
    local name="WITH_${item^^}"
    name="${name//-/_}"
    if [[ "${!name:-0}" == 1 ]]; then extras+=("$item"); fi
  done
  if (( ${WITH_DOCKER_DESKTOP:-0} )); then extras+=(docker-desktop); fi
  if (( ${#extras[@]} )); then
    local IFS=,
    printf '%s\n' "${extras[*]}"
  else printf '%s\n' none; fi
}
install_status_check() {
  local profile="$1" extras="${2:-none}" pkg raw
  local -A seen=()
  INSTALL_STATUS_TOTAL=0
  INSTALL_STATUS_PRESENT=0
  INSTALL_STATUS_MISSING=""
  while IFS= read -r pkg; do
    [[ -n "$pkg" && -z "${seen[$pkg]+x}" ]] || continue
    raw="$pkg"
    pkg="$(package_resolve "$raw")"
    [[ -z "${seen[$pkg]+x}" ]] || continue
    seen["$pkg"]=1
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if has_package "$raw"; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      if [[ -n "$INSTALL_STATUS_MISSING" ]]; then INSTALL_STATUS_MISSING+=","; fi
      INSTALL_STATUS_MISSING+="$pkg"
    fi
  done < <(
    install_status_packages "$profile" "$extras"
    if [[ "$profile" != premium ]]; then install_status_extras "$extras"; fi
  )
  if [[ "$profile" != premium ]] && profile_has "$extras" virtualbox; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if virtualbox_installed && virtualbox_driver_available; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}virtualbox"
    fi
  fi
  if [[ "$profile" != premium ]] && profile_has "$extras" docker; then
    local docker_check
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
  if [[ "$profile" != premium ]]; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if (
      set +u
      export NVM_DIR="${NVM_DIR:-${XDG_CONFIG_HOME:+$XDG_CONFIG_HOME/nvm}}"
      export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
      [[ -s "$NVM_DIR/nvm.sh" ]] &&
        source "$NVM_DIR/nvm.sh" --no-use &&
        nvm use default >/dev/null 2>&1 &&
        [[ "$(command -v node)" == "$NVM_DIR/"* ]] &&
        node --version >/dev/null && npm --version >/dev/null
    ); then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}nvm-node-npm"
    fi
  fi
  if [[ "$profile" != premium ]]; then
    # Version 1 records predate Mise; checking them must not invent a new requirement.
    if [[ ",$extras," != *,legacy-v1,* ]]; then
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if mise_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}mise"; fi
    fi
    if ! profile_has "$extras" dotnet; then
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if dotnet_user_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}dotnet-sdk-user-10"; fi
    fi
    if profile_has "$extras" dotnet11; then
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if dotnet_user_installed 11; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}dotnet-sdk-user-11"; fi
    fi
    if profile_has "$extras" nix; then
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if nix_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}nix"; fi
    fi
    if profile_has "$extras" vscode; then
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if vscode_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}code"; fi
    fi
  fi
  if [[ "${DESKTOP_KIND:-other}" != other ]] && profile_has "$extras" whatsie; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if whatsie_installed; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}whatsie-flatpak"
    fi
  fi
  if [[ "$profile" != premium && "${DESKTOP_KIND:-other}" != other ]] && profile_has "$extras" ai; then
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
  if [[ "$profile" != premium ]] && profile_has "$extras" ai; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if desktop_commander_installed; then
      INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
    else
      INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}desktop-commander"
    fi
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
    if [[ "${DESKTOP_KIND:-other}" != other ]]; then
      executables+=(chatgpt)
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+2))
      if eclipse_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}eclipse"; fi
      if google_ide_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}antigravity-ide"; fi
    fi
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    if google_sdk_installed; then INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1)); else INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}google-python-sdks"; fi
    for executable in "${executables[@]}"; do
      INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
      if { [[ "$executable" == code ]] && vscode_installed; } || { [[ "$executable" != code ]] && dev_ai_command_exists "$executable"; }; then
        INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
      else
        INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}$executable"
      fi
    done
  fi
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
  if profile_has "$extras" dotnet; then
  INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
  if dotnet10_available; then
    INSTALL_STATUS_PRESENT=$((INSTALL_STATUS_PRESENT+1))
  else
    INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}dotnet10-executaveis"
  fi
  fi
  if profile_has "$extras" native-stack; then
  local php_missing count=0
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
  # Presenca do pacote sem executavel pode indicar instalacao danificada.
  if [[ "$profile" != dev && "${DESKTOP_KIND:-other}" == kde ]] && ! command -v krema >/dev/null 2>&1; then
    if [[ ",$INSTALL_STATUS_MISSING," != *",krema,"* ]]; then
      INSTALL_STATUS_MISSING+=",krema-executavel"
    fi
  fi
  if [[ "$profile" != dev ]] && { [[ "${DESKTOP_KIND:-other}" != kde && "${DESKTOP_KIND:-other}" != cinnamon ]] || [[ "${VISUAL_SKIPPED:-0}" == 1 ]]; }; then
    INSTALL_STATUS_TOTAL=$((INSTALL_STATUS_TOTAL+1))
    INSTALL_STATUS_MISSING+="${INSTALL_STATUS_MISSING:+,}perfil-visual-incompativel"
  fi
  [[ -z "$INSTALL_STATUS_MISSING" ]]
}
install_status_read() {
  local path="$1" field="$2"
  [[ -f "$path" && ! -L "$path" ]] || return 0
  # Nunca execute ("source") os dados de estado.
  sed -n "s/^$field=//p" "$path" | head -1
}
install_status_write() {
  local profile="$1" state="$2" extras="${3:-none}" origin="${4:-instalador}" details="${5:-}"
  local root file temp
  case "$profile" in premium|dev|full) ;; *) return 2 ;; esac
  case "$state" in concluido|parcial|falhou) ;; *) return 2 ;; esac
  root="$(install_status_root)"
  mkdir -p -m 700 "$root" || return 1
  chmod 700 "$root" || return 1
  file="$root/$profile.state"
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
  chmod 600 "$temp" || { rm -f "$temp"; return 1; }
  mv -f -- "$temp" "$file"
}
install_status_display() {
  local name display_name file saved origin extras missing result total present
  local root="$(install_status_root)"
  printf '%-15s %-16s %-14s %-16s %s\n' 'PERFIL' 'REGISTRO' 'PACOTES' 'ORIGEM' 'DETALHES'
  for name in premium dev full; do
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
install_status_verify() {
  local profile="$1" extras="${2:-none}" display_name="$1"
  [[ "$display_name" != dev ]] || display_name=dev-fullstack
  case "$profile" in premium|dev|full) ;; *) return 2 ;; esac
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
