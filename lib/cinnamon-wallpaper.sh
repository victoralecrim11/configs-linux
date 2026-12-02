#!/usr/bin/env bash
# Independent Cinnamon wallpaper policy. No changes on source or dry-run.
cinnamon_wallpaper_resolve() {
  local profile="$1" data="$2" image="" bg accent glow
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
    mkdir -p -- "$dir" || return 1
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
  [[ -f "$image" && -s "$image" && -r "$image" ]] || return 1
  printf '%s\n' "$image"
}
cinnamon_wallpaper_apply() {
  local image="$1" uri key schema=org.cinnamon.desktop.background slide=org.cinnamon.desktop.background.slideshow
  [[ -f "$image" && -s "$image" && -r "$image" ]] || return 1
  uri="$(python3 -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).resolve().as_uri())' "$image")" || return 1
  for key in picture-uri picture-options picture-opacity; do
    [[ "$(gsettings writable "$schema" "$key")" == true ]] || return 1
  done
  if gsettings list-keys "$slide" 2>/dev/null | grep -Fxq slideshow-enabled; then
    [[ "$(gsettings writable "$slide" slideshow-enabled)" == true ]] || return 1
    gsettings set "$slide" slideshow-enabled false || return 1
  fi
  gsettings set "$schema" picture-options zoom &&
  gsettings set "$schema" picture-opacity 100 &&
  gsettings set "$schema" picture-uri "$uri" || return 1
  [[ "$(gsettings get "$schema" picture-uri)" == "'$uri'" ]] || return 1
  info "Wallpaper Cinnamon: $image"
}
