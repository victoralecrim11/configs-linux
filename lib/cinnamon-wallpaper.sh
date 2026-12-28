#!/usr/bin/env bash
# Resolve o wallpaper de cada receita Cinnamon e aplica a URI na área de trabalho sem trocar o
# perfil por outro.
# Independent Cinnamon wallpaper policy. No changes on source or dry-run.
# Retorna o caminho do wallpaper da receita, gerando recurso próprio quando previsto.
cinnamon_wallpaper_resolve() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local profile="$1" data="$2" image="" bg accent glow
  # Seleciona a implementação aplicável ao valor de "$profile"; os demais casos seguem os seus
  # próprios caminhos.
  case "$profile" in
    cinnamon-catppuccin)
      image="${CINNAMON_CATPPUCCIN_WALLPAPER:-$ROOT/assets/cinnamon-catppuccin-skyline.svg}" ;;
    cinnamon-windows11)
      image="${CINNAMON_WINDOWS11_WALLPAPER:-$ROOT/assets/windows11-inspired.svg}" ;;
    cinnamon-sweet)
      image="${CINNAMON_SWEET_WALLPAPER:-}"
      bg='#171322'; accent='#e66bcb'; glow='#6845ad' ;;
    cinnamon-macos)
      image="${CINNAMON_MACOS_WALLPAPER:-}"
      bg='#101b36'; accent='#8ad7ff'; glow='#356c9e' ;;
    cinnamon-minimalist)
      image="${CINNAMON_MINIMALIST_WALLPAPER:-}"
      bg='#171c22'; accent='#526873'; glow='#2c353e' ;;
    *) return 1 ;;
  esac
  if [[ -z "$image" ]]; then
    local dir="$data/backgrounds/linux-hybrid"
    image="$dir/$profile.svg"
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p -- "$dir" || return 1
    # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
    if [[ ! -e "$image" && ! -L "$image" ]]; then
      (set -o noclobber; cat > "$image" <<SVG
<svg xmlns="http://www.w3.org/2000/svg" width="2560" height="1440" viewBox="0 0 2560 1440">
<defs><linearGradient id="g" x2="1" y2="1"><stop stop-color="$bg"/><stop offset="1" stop-color="$glow"/></linearGradient></defs>
<rect width="2560" height="1440" fill="url(#g)"/>
<circle cx="2050" cy="350" r="420" fill="$accent" opacity=".13"/>
<path d="M0 1100 Q1000 350 2560 1000 V1440 H0Z" fill="$bg" opacity=".85"/>
</svg>
SVG
      ) || return 1
    fi
  fi
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -f "$image" && -s "$image" && -r "$image" ]] || return 1
  printf '%s\n' "$image"
}
# Converte a imagem em URI e grava os valores de background suportados pelo Cinnamon.
cinnamon_wallpaper_apply() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local image="$1" uri key schema=org.cinnamon.desktop.background slide=org.cinnamon.desktop.background.slideshow
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -f "$image" && -s "$image" && -r "$image" ]] || return 1
  uri="$(python3 -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).resolve().as_uri())' "$image")" || return 1
  # Percorre os itens disponíveis, usando key como o elemento corrente de cada iteração.
  for key in picture-uri picture-options picture-opacity; do
    # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
    [[ "$(gsettings writable "$schema" "$key")" == true ]] || return 1
  done
  if gsettings list-keys "$slide" 2>/dev/null | grep -Fxq slideshow-enabled; then
    # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
    [[ "$(gsettings writable "$slide" slideshow-enabled)" == true ]] || return 1
    # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
    gsettings set "$slide" slideshow-enabled false || return 1
  fi
  # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
  gsettings set "$schema" picture-options zoom &&
  # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
  gsettings set "$schema" picture-opacity 100 &&
  # Grava exclusivamente a chave GSettings selecionada, mantendo as demais chaves.
  gsettings set "$schema" picture-uri "$uri" || return 1
  # Cinnamon 6.8+ migrates the legacy URI to the per-monitor list and
  # clears picture-uri asynchronously. Verify the persistent representation.
  if gsettings list-keys "$schema" 2>/dev/null | grep -Fxq picture-uri-list; then
    local attempt value
    # Percorre os itens disponíveis, usando attempt como o elemento corrente de cada iteração.
    for attempt in {1..20}; do
      value="$(gsettings get "$schema" picture-uri-list)" || return 1
      if [[ "$value" == *"'$uri'"* ]]; then info "Wallpaper Cinnamon: $image"; return 0; fi
      sleep 0.1
    done
    warn "Wallpaper nao confirmado na lista por monitor."
    return 1
  fi
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$(gsettings get "$schema" picture-uri)" == "'$uri'" ]] || return 1
  info "Wallpaper Cinnamon: $image"
}
