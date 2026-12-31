#!/usr/bin/env bash
# Define a política única de extras: plano, instalação e inventário concordam inclusive para
# registros legados.
# Single policy for the plan, installation and inventory. A legacy record
# keeps its original requirements; a new profile defaults to the clean base.
# Interpreta a lista de extras e expande all-tools/legacy-v1 somente nos grupos previstos.
profile_has() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local extras=",${1:-none}," group="$2"
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  # A opcao Flatpak substitui somente VS Code nativo inclusive em all-tools.
  if [[ "$group" == vscode && "$extras" == *,vscode-flatpak,* ]]; then return 1; fi
  [[ "$extras" == *",$group,"* ]] && return 0
  # Seleciona a implementação aplicável ao valor de "$group"; os demais casos seguem os seus
  # próprios caminhos.
  case "$group" in
    native-stack|dotnet|ai|docker|virtualbox|system-tools|whatsie)
      # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
      [[ "$extras" == *,all-tools,* || "$extras" == *,legacy-v1,* ]] && return 0 ;;
    rider)
      [[ "${DESKTOP_KIND:-other}" != other && "$extras" == *,all-tools,* ]] && return 0 ;;
    vscode)
      [[ "${DESKTOP_KIND:-other}" != other ]] &&
        # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
        [[ "$extras" == *,all-tools,* || "$extras" == *,legacy-v1,* ]] && return 0 ;;
  esac
  if [[ "$group" == dotnet && "$extras" == *,native-stack,* ]]; then return 0; fi
  if [[ "$group" == docker && "$extras" == *,docker-desktop,* ]]; then return 0; fi
  return 1
}
# Lê os extras salvos considerando a compatibilidade de registros v1.
profile_record_extras() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local file="$1" flags version
  flags="$(install_status_read "$file" extras)"
  version="$(install_status_read "$file" version)"
  if [[ "$version" == 1 ]]; then
    printf '%s\n' "legacy-v1${flags:+,$flags}"
  else
    printf '%s\n' "${flags:-none}"
  fi
}
