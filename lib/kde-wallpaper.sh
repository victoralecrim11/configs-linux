#!/usr/bin/env bash
# Mapeia receitas visuais KDE para imagens locais e aplica wallpaper por sessão/desktop.
# Wallpaper policy shared by KDE presets. Source only; no changes on import.
# Resolve o wallpaper da receita no disco sem depender de uma URL remota durante a aplicação.
kde_wallpaper_resolve() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local recipe="$1" data="$2" root candidate
  # Seleciona a implementação aplicável ao valor de "$recipe"; os demais casos seguem os seus
  # próprios caminhos.
  case "$recipe" in
    windows11-modern)
      root="$data/wallpapers/linux-hybrid"
      candidate="$root/windows11-modern.svg"
      # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
      mkdir -p -- "$root" || return 1
      # Verifica links simbólicos antes de tocar em arquivos, para não alterar destinos inesperados.
      if [[ ! -e "$candidate" && ! -L "$candidate" ]]; then
        # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de
        # backup/atualização.
        cp -- "$(dirname -- "${BASH_SOURCE[0]}")/../assets/windows11-inspired.svg" "$candidate" || return 1
      fi
      # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
      [[ -s "$candidate" ]] && printf '%s\n' "$candidate" && return 0
      ;;
    garuda-dr460nized)
      candidate="$data/wallpapers/garuda-wallpapers/Maldrakor.jpg"
      # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
      [[ -s "$candidate" ]] && printf '%s\n' "$candidate" && return 0
      ;;
    layan-minimalist-modern)
      # Percorre os itens disponíveis, usando root como o elemento corrente de cada iteração.
      for root in "$data/wallpapers/Layan" /usr/share/wallpapers/Layan; do
        [[ -d "$root/contents/images" ]] || continue
        candidate="$(find "$root/contents/images" -maxdepth 1 -type f -size +0c \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -print | LC_ALL=C sort | head -n 1)"
        # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
        [[ -n "$candidate" ]] && printf '%s\n' "$candidate" && return 0
      done
      ;;
    sweet-kde-videoyt|catppuccin-mocha-videoyt)
      # Original video images are not licensed/confirmed. Original SVG fallback.
      local bg accent glow
      if [[ "$recipe" == sweet-kde-videoyt ]]; then
        bg='#171322'; accent='#e66bcb'; glow='#6845ad'
      else
        bg='#1e1e2e'; accent='#cba6f7'; glow='#45475a'
      fi
      root="$data/wallpapers/linux-hybrid"
      candidate="$root/$recipe.svg"
      # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
      mkdir -p -- "$root" || return 1
      # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
      if [[ ! -s "$candidate" ]]; then
        cat > "$candidate" <<SVG
<svg xmlns="http://www.w3.org/2000/svg" width="2560" height="1440" viewBox="0 0 2560 1440">
<defs><linearGradient id="g" x2="1" y2="1"><stop stop-color="$bg"/><stop offset="1" stop-color="$glow"/></linearGradient></defs>
<rect width="2560" height="1440" fill="url(#g)"/>
<circle cx="2050" cy="350" r="420" fill="$accent" opacity=".13"/>
<path d="M0 1100 Q1000 350 2560 1000 V1440 H0Z" fill="$bg" opacity=".85"/>
</svg>
SVG
      fi
      # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
      [[ -s "$candidate" ]] && printf '%s\n' "$candidate" && return 0
      ;;
    breeze-classico|breeze-escuro-dock)
      # Percorre os itens disponíveis, usando root como o elemento corrente de cada iteração.
      for root in "$data/wallpapers/Nuvole" /usr/share/wallpapers/Nuvole "$data/wallpapers/Next" /usr/share/wallpapers/Next; do
        [[ -d "$root" ]] || continue
        local variant=images
        [[ "$recipe" != breeze-escuro-dock || ! -d "$root/contents/images_dark" ]] || variant=images_dark
        [[ -d "$root/contents/$variant" ]] || continue
        candidate="$(find "$root/contents/$variant" -maxdepth 1 -type f -size +0c \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \) -print | LC_ALL=C sort | head -n 1)"
        # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
        [[ -n "$candidate" ]] && printf '%s\n' "$candidate" && return 0
      done
      ;;
  esac
  return 1
}
# Envia a URI da imagem aos desktops Plasma via API da sessão.
kde_wallpaper_apply() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local wallpaper="$1" config="$2" uri json js attempt
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -s "$wallpaper" ]] || return 1
  uri="$(python3 -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).resolve().as_uri())' "$wallpaper")" || return 1
  json="$(python3 -c 'import json,sys; print(json.dumps(sys.argv[1]))' "$uri")" || return 1
  js="var ds=desktops(); if(!ds.length){throw new Error('No desktops');} for(var i=0;i<ds.length;i++){var d=ds[i];d.wallpaperPlugin='org.kde.image';d.currentConfigGroup=['Wallpaper','org.kde.image','General'];d.writeConfig('Image',$json);}"
  # Percorre os itens disponíveis, usando attempt como o elemento corrente de cada iteração.
  for attempt in {1..15}; do
    if busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s "$js" >/dev/null 2>&1; then
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file "$config/kscreenlockerrc" --group Greeter --key WallpaperPlugin org.kde.image &&
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file "$config/kscreenlockerrc" --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "$uri"
      return $?
    fi
    sleep 1
  done
  return 1
}
