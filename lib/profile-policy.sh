#!/usr/bin/env bash
# Single policy for the plan, installation and inventory. A legacy record
# keeps its original requirements; a new profile defaults to the clean base.
profile_has() {
  local extras=",${1:-none}," group="$2"
  [[ "$extras" == *",$group,"* ]] && return 0
  case "$group" in
    native-stack|dotnet|ai|docker|virtualbox|system-tools|whatsie)
      [[ "$extras" == *,all-tools,* || "$extras" == *,legacy-v1,* ]] && return 0 ;;
    vscode)
      [[ "${DESKTOP_KIND:-other}" != other ]] &&
        [[ "$extras" == *,all-tools,* || "$extras" == *,legacy-v1,* ]] && return 0 ;;
  esac
  if [[ "$group" == dotnet && "$extras" == *,native-stack,* ]]; then return 0; fi
  if [[ "$group" == docker && "$extras" == *,docker-desktop,* ]]; then return 0; fi
  return 1
}
profile_record_extras() {
  local file="$1" flags version
  flags="$(install_status_read "$file" extras)"
  version="$(install_status_read "$file" version)"
  if [[ "$version" == 1 ]]; then
    printf '%s\n' "legacy-v1${flags:+,$flags}"
  else
    printf '%s\n' "${flags:-none}"
  fi
}
