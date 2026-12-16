#!/usr/bin/env bash
# LM Studio Desktop via AppImage oficial, instalado no usuario.
lm_studio_installed() {
  [[ -x "$HOME/.local/opt/lm-studio/LM-Studio.AppImage" ]] ||
    command -v lm-studio >/dev/null 2>&1 ||
    command -v lmstudio >/dev/null 2>&1 ||
    { [[ "${DISTRO_BACKEND:-}" == cachyos ]] && pacman -Q lm-studio >/dev/null 2>&1; } ||
    { [[ "${DISTRO_BACKEND:-}" != cachyos ]] &&
      dpkg-query -W -f='${Status}' lm-studio 2>/dev/null | grep -q '^install ok installed$'; }
}

setup_lm_studio() {
  if lm_studio_installed; then info "LM Studio ja disponivel; instalacao preservada."; return 0; fi
  local arch tmp checksum target desktop
  case "$(uname -m)" in
    x86_64) arch=x64 ;;
    aarch64|arm64) arch=arm64 ;;
    *) die "Arquitetura sem AppImage LM Studio: $(uname -m)" ;;
  esac
  target="$HOME/.local/opt/lm-studio/LM-Studio.AppImage"
  desktop="${XDG_DATA_HOME:-$HOME/.local/share}/applications/linux-hybrid-lm-studio.desktop"
  [[ ! -e "$target" && ! -e "$desktop" ]] ||
    die "Arquivos LM Studio existentes em $target ou $desktop; revise antes de instalar."
  tmp="$(mktemp -d)"
  if ! curl --proto '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
    "https://lmstudio.ai/download?os=linux&arch=$arch" -o "$tmp/page.html"; then
    rm -rf -- "$tmp"; die "Falha ao obter checksums do LM Studio."
  fi
  if ! checksum="$(python3 - "$tmp/page.html" "$arch" <<'PY'
import json, re, sys
page = open(sys.argv[1], encoding="utf-8").read().replace('\\"', '"')
marker = '"linuxInstallerSha512ByArch":'
start = page.find(marker)
if start < 0:
    raise SystemExit("Checksums LM Studio indisponiveis")
data, _ = json.JSONDecoder().raw_decode(page[start + len(marker):].lstrip())
digest = data[sys.argv[2]]["appImageSha512"]
if not re.fullmatch(r"[0-9a-fA-F]{128}", digest):
    raise SystemExit("Checksum LM Studio invalido")
print(digest.lower())
PY
  )"; then
    rm -rf -- "$tmp"; die "Falha ao interpretar checksum oficial do LM Studio."
  fi
  if ! curl --proto '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
    "https://lmstudio.ai/download/latest/linux/$arch?format=AppImage" -o "$tmp/LM-Studio.AppImage"; then
    rm -rf -- "$tmp"; die "Falha ao baixar LM Studio."
  fi
  if ! printf '%s  %s\n' "$checksum" "$tmp/LM-Studio.AppImage" | sha512sum --check --status ||
    [[ "$(head -c 4 "$tmp/LM-Studio.AppImage" | od -An -tx1 | tr -d ' \n')" != 7f454c46 ]]; then
    rm -rf -- "$tmp"; die "Checksum ou formato AppImage invalido. Tente novamente."
  fi
  package_install_safe "FUSE 2 para AppImage" libfuse2t64
  has_package libfuse2t64 || { rm -rf -- "$tmp"; die "FUSE 2 indisponivel."; }
  mkdir -p -- "$(dirname "$target")" "$(dirname "$desktop")"
  install -m 0755 "$tmp/LM-Studio.AppImage" "$target" ||
    { rm -rf -- "$tmp"; die "Falha ao instalar AppImage."; }
  rm -rf -- "$tmp"
  # Cria entrada de menu sem sobrescrever arquivos existentes.
  python3 - "$target" "$desktop" <<'PY' || die "Falha ao criar atalho LM Studio."
import sys
target, desktop = sys.argv[1:]
escaped = target.replace("\\", "\\\\").replace('"', '\\"')
for char in (chr(36), chr(96)):
    escaped = escaped.replace(char, "\\" + char)
with open(desktop, "x", encoding="utf-8") as f:
    f.write('[Desktop Entry]\nType=Application\nName=LM Studio\n')
    f.write('Exec="' + escaped.replace("%", "%%") + '" %U\n')
    f.write('Icon=applications-development\nTerminal=false\nCategories=Development;Science;\n')
PY
  info "LM Studio instalado em $target. Modelos e servidor nao foram iniciados."
}
