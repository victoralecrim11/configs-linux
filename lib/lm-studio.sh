#!/usr/bin/env bash
# Instala AppImage LM Studio no HOME após conferir arquitetura, integridade e formato; não baixa
# modelos.
# LM Studio Desktop via AppImage oficial, instalado no usuario.
# Detecta o AppImage LM Studio instalado.
lm_studio_installed() {
  [[ -x "$HOME/.local/opt/lm-studio/LM-Studio.AppImage" ]] ||
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    command -v lm-studio >/dev/null 2>&1 ||
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    command -v lmstudio >/dev/null 2>&1 ||
    has_package lm-studio

}

# Valida SHA-512, arquitetura e FUSE antes de disponibilizar AppImage e entrada de menu.
setup_lm_studio() {
  if lm_studio_installed; then info "LM Studio ja disponivel; instalacao preservada."; return 0; fi
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if ! command -v curl >/dev/null || ! command -v python3 >/dev/null; then
    warn "LM Studio: curl ou Python indisponivel."
    return 0
  fi
  local arch tmp checksum target desktop
  # Seleciona a implementação aplicável ao valor de "$(uname -m)"; os demais casos seguem os seus
  # próprios caminhos.
  case "$(uname -m)" in
    x86_64) arch=x64 ;;
    aarch64|arm64) arch=arm64 ;;
    *) die "Arquitetura sem AppImage LM Studio: $(uname -m)" ;;
  esac
  target="$HOME/.local/opt/lm-studio/LM-Studio.AppImage"
  # Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
  desktop="${XDG_DATA_HOME:-$HOME/.local/share}/applications/linux-hybrid-lm-studio.desktop"
  [[ ! -e "$target" && ! -e "$desktop" ]] ||
    die "Arquivos LM Studio existentes em $target ou $desktop; revise antes de instalar."
  package_install_optional "FUSE 2 para AppImage" libfuse2t64
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if ! has_package libfuse2t64; then warn "LM Studio: FUSE 2 indisponivel; AppImage nao instalado."; return 0; fi
  # Cria um destino temporário exclusivo para evitar colisões ou escrita em arquivo existente.
  tmp="$(mktemp -d)"
  # Avalia o resultado da etapa; o ramo de falha impede presumir que a instalação/transferência
  # ocorreu.
  if ! curl --proto '=https' --tlsv1.2 --fail --show-error --location --retry 2 \
    "https://lmstudio.ai/download?os=linux&arch=$arch" -o "$tmp/page.html"; then
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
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
