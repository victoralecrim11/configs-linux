#!/usr/bin/env bash
# Registra presets KDE e instala recursos dos temas sob demanda; não ativa automaticamente a sessão.
# Catalogo portavel de receitas visuais; nao exporta snapshots pessoais.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
MANAGER="$ROOT/scripts/perfis-kde.sh"
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/linux-hybrid/profiles"
# Resolve o caminho conforme XDG, respeitando diretórios personalizados do usuário.
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/linux-hybrid/visual-assets"
# Descreve a interface de linha de comando.
usage() {
  cat <<'HELP'
Catalogo de perfis visuais KDE 6
  bash scripts/catalogo-visual-kde.sh listar
  bash scripts/catalogo-visual-kde.sh instalar NOME [--dry-run]
  bash scripts/catalogo-visual-kde.sh instalar-todos [--dry-run]
Perfis: sweet-kde-videoyt, layan-minimalist-modern, catppuccin-mocha-videoyt, garuda-dr460nized, breeze-escuro-dock, breeze-classico, windows11-modern
Instalar registra os perfis SEM APLICAR a aparencia. Perfis existentes sao preservados.
Para ativar: bash scripts/perfis-kde.sh aplicar NOME
O preset Sweet reproduz os componentes conhecidos, nao garante identidade pixel a pixel.
HELP
}
profiles=(sweet-kde-videoyt layan-minimalist-modern catppuccin-mocha-videoyt garuda-dr460nized breeze-escuro-dock breeze-classico windows11-modern)
# Retorna os detalhes do preset solicitado.
description() {
  # Seleciona a implementação aplicável ao valor de "$1"; os demais casos seguem os seus próprios
  # caminhos.
  case "$1" in
    sweet-kde-videoyt) echo "Sweet escuro, Candy Icons, Sweet-Dark, blur e Krema inferior (referencia YouTube; wallpaper original nao incluso)" ;;
    layan-minimalist-modern) echo "Layan Dark, Kvantum, icones Tela, wallpaper Layan e dock Krema inferior (referencia visual)" ;;
    catppuccin-mocha-videoyt) echo "Catppuccin Mocha Mauve, painel superior, Krema inferior auto-oculta; wallpaper do video nao incluido" ;;
    garuda-dr460nized) echo "Sweet Dark, BeautyLine, wallpaper Maldrakor, blur, Magic Lamp e Krema inferior (inspirado no Garuda)" ;;
    breeze-escuro-dock) echo "Breeze Dark, icones Breeze, painel superior e Krema inferior" ;;
    windows11-modern) echo "Windows 11 inspirado: Breeze Dark, painel inferior, menu e tarefas centrais, bandeja direita, wallpaper azul; sem Krema" ;;
    breeze-classico) echo "Breeze Dark classico, painel inferior e dock desligada" ;;
    *) echo "Perfil desconhecido: $1" >&2; exit 2 ;;
  esac
}
# Copia recursos visuais para o destino previsto sem aplicar o preset.
asset_copy() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local repo="$1" branch="$2" target="$3" source="$CACHE/$1" url
  # Seleciona a implementação aplicável ao valor de "$repo"; os demais casos seguem os seus próprios
  # caminhos.
  case "$repo" in
    Sweet-plasma6) url=https://github.com/EliverLara/Sweet.git ;;
    Sweet-kde) url=https://github.com/EliverLara/Sweet-kde.git ;;
    candy-icons) url=https://github.com/EliverLara/candy-icons.git ;;
    *) return 2 ;;
  esac
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -d "$source/.git" ]]; then
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p "$CACHE"
    git clone --quiet --depth=1 ${branch:+--branch "$branch"} "$url" "$source"
  fi
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -d "$source" ]] || return 1
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p "$target"
  tar -C "$source" --exclude=.git -cf - . | tar -C "$target" -xf -
}
# Obtém os recursos do tema Sweet necessários à receita.
install_sweet() {
  local data="${XDG_DATA_HOME:-$HOME/.local/share}" k="$CACHE/Sweet-plasma6/kde"
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v git >/dev/null || { echo "git necessario para instalar Sweet" >&2; exit 1; }
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -d "$CACHE/Sweet-plasma6/.git" ]]; then
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p "$CACHE"
    git clone --quiet --depth=1 --branch dark-plasma-6 https://github.com/EliverLara/Sweet.git "$CACHE/Sweet-plasma6"
  fi
  # Cache do clone e usado como fonte para copiar apenas os subdiretorios pertinentes.
  mkdir -p "$data/plasma/desktoptheme/Sweet" "$data/plasma/look-and-feel/Sweet" \
    "$data/color-schemes" "$data/aurorae/themes" "$data/icons"
  asset_copy Sweet-kde "" "$data/plasma/desktoptheme/Sweet"
  # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
  cp -a "$k/look-and-feel/." "$data/plasma/look-and-feel/Sweet/"
  # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
  cp -n "$k/colorschemes/Sweet.colors" "$data/color-schemes/Sweet.colors"
  # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
  cp -a -n "$k/aurorae/Sweet-Dark" "$data/aurorae/themes/"
  # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
  cp -a -n "$k/cursors/Sweet-cursors" "$data/icons/"
  asset_copy candy-icons "" "$data/icons/candy-icons"
}
# Instala os ícones Tela usados pelo catálogo.
install_tela() {
  local source="$CACHE/Tela-icon-theme" data="${XDG_DATA_HOME:-$HOME/.local/share}"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$data/icons/Tela-dark/index.theme" || -f "$HOME/.icons/Tela-dark/index.theme" || -f /usr/share/icons/Tela-dark/index.theme ]]; then
    return 0
  fi
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p "$CACHE" "$data/icons" || return 1
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -d "$source/.git" ]]; then
    git clone --quiet --depth=1 https://github.com/vinceliuice/Tela-icon-theme.git "$source" || return 1
  fi
  (cd "$source" && bash ./install.sh -d "$data/icons" standard) || return 1
  [[ -f "$data/icons/Tela-dark/index.theme" ]]
}
# Prepara o tema Layan no escopo do usuário.
install_layan() {
  local source="$CACHE/Layan-kde"
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v git >/dev/null || { echo "git necessario para instalar Layan" >&2; exit 1; }
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -d "$source/.git" ]]; then
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p "$CACHE"
    git clone --quiet --depth=1 https://github.com/vinceliuice/Layan-kde.git "$source"
  fi
  # Instalador upstream executado como usuario normal (sem sudo).
  (cd "$source" && bash ./install.sh)
  install_tela || printf '[AVISO] Tela-dark indisponivel; o preset usara Breeze se necessario.\n' >&2
}

# Instala apenas arquivos de tema no XDG_DATA_HOME. Nao executa o instalador
# upstream (que aplicaria o tema ao Plasma antes de registrar o preset).
# Instala recursos Catppuccin da receita visual.
install_catppuccin() {
  local data="${XDG_DATA_HOME:-$HOME/.local/share}"
  local source="$CACHE/catppuccin-kde"
  local theme="Catppuccin-Mocha-Mauve"
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v git >/dev/null || { echo "git necessario para instalar Catppuccin" >&2; exit 1; }
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -d "$source/.git" ]]; then
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p "$CACHE"
    git clone --quiet --depth=1 https://github.com/catppuccin/kde.git "$source"
  fi
  local colors="$source/generated/color-schemes/CatppuccinMochaMauve.colors"
  local defaults="$source/generated/look-and-feel/Classic/$theme/contents/defaults"
  local metadata="$source/generated/look-and-feel/Classic/$theme"
  local base="$source/Resources/LookAndFeel/Catppuccin-Mocha-Global"
  local aurorae="$source/Resources/Aurorae/CatppuccinMocha-Classic"
  [[ -f "$colors" && -f "$defaults" && -f "$metadata/metadata.json" &&
     -d "$base" && -d "$aurorae" ]] || {
    echo "Estrutura Catppuccin upstream mudou; nada sera aplicado. Revise o preset." >&2
    return 1
  }
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p "$data/color-schemes" "$data/aurorae/themes" "$data/plasma/look-and-feel"
  # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
  cp -n "$colors" "$data/color-schemes/"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -d "$data/aurorae/themes/CatppuccinMocha-Classic" ]]; then
    # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
    cp -a "$aurorae" "$data/aurorae/themes/"
    # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
    cp -n "$source/Resources/Aurorae/Common/Catppuccin-Classicrc" \
      "$data/aurorae/themes/CatppuccinMocha-Classic/CatppuccinMocha-Classicrc"
  fi
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -d "$data/plasma/look-and-feel/$theme" ]]; then
    # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
    cp -a "$base" "$data/plasma/look-and-feel/$theme"
    # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
    cp -a "$metadata/metadata.json" "$metadata/metadata.desktop" \
      "$data/plasma/look-and-feel/$theme/"
    # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
    cp -a "$defaults" "$data/plasma/look-and-feel/$theme/contents/defaults"
  fi
}
# Obtém os recursos Garuda necessários ao preset.
install_garuda() {
  local data="${XDG_DATA_HOME:-$HOME/.local/share}"
  local source="$CACHE/beautyline" icon_index wallpaper="$CACHE/Maldrakor.jpg"
  install_sweet
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p "$CACHE" "$data/icons" "$data/wallpapers/garuda-wallpapers"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -d "$source/.git" ]]; then
    git clone --quiet --depth=1 https://gitlab.com/garuda-linux/themes-and-settings/artwork/beautyline.git "$source"
  fi
  icon_index="$(find "$source" -name index.theme -type f -print -quit)"
  [[ -n "$icon_index" ]] || { echo "BeautyLine: index.theme nao encontrado" >&2; return 1; }
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -f "$data/icons/BeautyLine/index.theme" ]]; then
    # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
    mkdir -p "$data/icons/BeautyLine"
    tar -C "$(dirname "$icon_index")" --exclude=.git -cf - . | tar -C "$data/icons/BeautyLine" -xf -
  fi
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ ! -s "$data/wallpapers/garuda-wallpapers/Maldrakor.jpg" ]]; then
    # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
    # seguinte.
    command -v curl >/dev/null || { echo "curl necessario para wallpaper" >&2; return 1; }
    # Transfere o recurso para o destino indicado; as opções HTTPS/falha devem ser mantidas.
    curl --fail --location --silent --show-error --output "$wallpaper.tmp" \
      https://gitlab.com/garuda-linux/themes-and-settings/artwork/garuda-wallpapers/-/raw/master/src/garuda-wallpapers/Maldrakor.jpg
    # Move ou substitui o recurso no destino definido depois das verificações anteriores.
    mv -- "$wallpaper.tmp" "$wallpaper"
    # Copia o arquivo ou conjunto indicado; as opções preservam a semântica de backup/atualização.
    cp -- "$wallpaper" "$data/wallpapers/garuda-wallpapers/Maldrakor.jpg"
  fi
}
# Grava uma chave KDE na configuração do preset selecionado.
set_key() { kwriteconfig6 --file "$1" --group "$2" --key "$3" "$4"; }
# Cria o snapshot do preset no catálogo sem ativá-lo na sessão atual.
register_one() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" dry="$2" p config dock colors icons look decoration
  description "$name" >/dev/null
  p="$DEST/$name"
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$p/.snapshot" ]]; then
    if [[ "$name" == layan-minimalist-modern && "$dry" == 0 ]]; then
      [[ "$EUID" -ne 0 ]] || { echo "Nao execute com sudo." >&2; return 1; }
      install_tela || { echo "Nao foi possivel instalar Tela-dark." >&2; return 1; }
    fi
    if [[ "$name" == garuda-dr460nized && "$dry" == 0 ]]; then
      [[ "$EUID" -ne 0 ]] || { echo "Nao execute com sudo." >&2; return 1; }
      install_garuda || return 1
    fi
    if [[ "$dry" == 0 ]]; then
      # Seleciona a implementação aplicável ao valor de "$name"; os demais casos seguem os seus
      # próprios caminhos.
      case "$name" in
        sweet-kde-videoyt|catppuccin-mocha-videoyt)
          [[ "$EUID" -ne 0 ]] || { echo "Nao execute com sudo." >&2; return 1; }
          if [[ "$name" == sweet-kde-videoyt ]]; then install_sweet; else install_catppuccin; install_tela; fi
          ;;
      esac
    fi
    printf '[EXISTE] %s (preservado, nao sobrescrito)\n' "$name"
    return 0
  fi
  # Seleciona a implementação aplicável ao valor de "$name"; os demais casos seguem os seus próprios
  # caminhos.
  case "$name" in
    sweet-kde-videoyt) dock=on; colors=Sweet; icons=candy-icons; look=Sweet; decoration=__aurorae__svg__Sweet-Dark ;;
    layan-minimalist-modern) dock=on; colors=Layan; icons=Tela-dark; look=com.github.vinceliuice.Layan; decoration=__aurorae__svg__Layan ;;
    catppuccin-mocha-videoyt) dock=on; colors=CatppuccinMochaMauve; icons=Tela-dark; look=Catppuccin-Mocha-Mauve; decoration=__aurorae__svg__CatppuccinMocha-Classic ;;
    garuda-dr460nized) dock=on; colors=Sweet; icons=BeautyLine; look=Sweet; decoration=__aurorae__svg__Sweet-Dark ;;
    breeze-escuro-dock) dock=on; colors=BreezeDark; icons=breeze; look=org.kde.breezedark.desktop; decoration= ;;
    windows11-modern) dock=off; colors=BreezeDark; icons=breeze; look=org.kde.breezedark.desktop; decoration= ;;
    breeze-classico) dock=off; colors=BreezeDark; icons=breeze; look=org.kde.breezedark.desktop; decoration= ;;
  esac
  printf '[PLANO] %s (dock=%s): %s\n' "$name" "$dock" "$(description "$name")"
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$dry" == 0 ]] || return 0
  [[ "$EUID" -ne 0 ]] || { echo "Nao execute com sudo." >&2; exit 1; }
  [[ "${XDG_CURRENT_DESKTOP:-}" == *KDE* || "${XDG_CURRENT_DESKTOP:-}" == *Plasma* ]] || {
    echo "Registre os perfis dentro da sessao KDE." >&2; exit 1;
  }
  # Valida a dependência executável antes de prosseguir; o status da consulta decide a ação
  # seguinte.
  command -v kwriteconfig6 >/dev/null || { echo "kwriteconfig6 ausente" >&2; exit 1; }
  if [[ "$name" == sweet-kde-videoyt ]]; then install_sweet; fi
  if [[ "$name" == garuda-dr460nized ]]; then install_garuda; fi
  if [[ "$name" == layan-minimalist-modern ]]; then
    install_layan
    # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
    if [[ ! -f "${XDG_DATA_HOME:-$HOME/.local/share}/icons/Tela-dark/index.theme" && ! -f "$HOME/.icons/Tela-dark/index.theme" && ! -f /usr/share/icons/Tela-dark/index.theme ]]; then
      icons=breeze
    fi
  fi
  if [[ "$name" == catppuccin-mocha-videoyt ]]; then install_catppuccin; install_tela; fi
  # O gerenciador marca uma captura como ativa; registrar um preset nao deve
  # mudar o indicador do perfil que o usuario realmente esta utilizando.
  local active="$DEST/.ativo" old_active="" had_active=0
  # Confere o estado do arquivo ou diretório indicado antes de utilizá-lo ou modificá-lo.
  if [[ -f "$active" ]]; then old_active="$(cat "$active")"; had_active=1; fi
  bash "$MANAGER" criar "$name" --dock "$dock"
  if [[ "$had_active" == 1 ]]; then
    printf '%s\n' "$old_active" > "$active"
  else
    # Remove apenas os caminhos explicitamente listados nesta etapa; mantenha a validação de destino
    # acima.
    rm -f -- "$active"
  fi
  config="$p/config"
  # Prepara os diretórios usados nesta etapa, sem sobrescrever o conteúdo existente.
  mkdir -p "$config"
  [[ -f "$config/kdeglobals" ]] || : > "$config/kdeglobals"
  [[ -f "$config/kwinrc" ]] || : > "$config/kwinrc"
  set_key "$config/kwinrc" org.kde.kdecoration2 ButtonsOnLeft ""
  set_key "$config/kwinrc" org.kde.kdecoration2 ButtonsOnRight IAX
  set_key "$config/kdeglobals" KDE LookAndFeelPackage "$look"
  set_key "$config/kdeglobals" Icons Theme "$icons"
  set_key "$config/kdeglobals" General ColorScheme "$colors"
  if [[ -n "$decoration" ]]; then
    set_key "$config/kwinrc" org.kde.kdecoration2 library org.kde.kwin.aurorae
    set_key "$config/kwinrc" org.kde.kdecoration2 theme "$decoration"
    # Percorre os itens disponíveis, usando effect como o elemento corrente de cada iteração.
    for effect in blurEnabled contrastEnabled magiclampEnabled; do
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file "$config/kwinrc" --group Plugins --key "$effect" --type bool true
    done
  fi
  if [[ "$name" == layan-minimalist-modern ]]; then
    # Efeitos discretos; wallpaper do tema instalado no diretorio local.
    kwriteconfig6 --file "$config/kwinrc" --group Plugins --key blurEnabled --type bool true
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file "$config/kwinrc" --group Plugins --key contrastEnabled --type bool true
  fi
  if [[ "$name" == garuda-dr460nized ]]; then
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file "$config/kwinrc" --group Plugins --key squashEnabled --type bool false
  fi
  if [[ "$name" == catppuccin-mocha-videoyt ]]; then
    # Top panel + Krema autohide are applied by the existing profile manager.
    # Wallpaper is resolved by the shared policy at activation.
    kwriteconfig6 --file "$config/kwinrc" --group Plugins --key blurEnabled --type bool true
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file "$config/kwinrc" --group Plugins --key contrastEnabled --type bool true
  fi
  if [[ "$name" == breeze-classico || "$name" == breeze-escuro-dock || "$name" == windows11-modern ]]; then
    # Nao herdar decoracao Sweet ao registrar perfis Breeze.
    set_key "$config/kwinrc" org.kde.kdecoration2 library org.kde.breeze
    set_key "$config/kwinrc" org.kde.kdecoration2 theme Breeze
  fi
  if [[ "$name" == windows11-modern ]]; then
    set_key "$config/plasmarc" Theme name default
  fi
  printf 'catalog_recipe=%s\n' "$name" >> "$p/info"
  printf '[CRIADO] %s (nao aplicado)\n' "$name"
}
# Seleciona a implementação aplicável ao valor de "${1:---help}"; os demais casos seguem os seus
# próprios caminhos.
case "${1:---help}" in
  -h|--help) usage ;;
  listar-nomes)
    printf '%s\n' "${profiles[@]}" ;;
  listar)
    # Percorre os itens disponíveis, usando name como o elemento corrente de cada iteração.
    for name in "${profiles[@]}"; do
      printf '%-24s %s%s\n' "$name" "$(description "$name")" "$([[ -f "$DEST/$name/.snapshot" ]] && echo ' [SALVO]' || true)"
    done ;;
  instalar|instalar-todos)
    action="$1"; name="${2:-}"; dry=0
    if [[ "$action" == instalar ]]; then
      [[ -n "$name" ]] || { usage; exit 2; }
      [[ "${3:-}" == "" || "${3:-}" == --dry-run ]] || { usage; exit 2; }
      [[ "${3:-}" != --dry-run ]] || dry=1
      register_one "$name" "$dry"
    else
      [[ "$name" == "" || "$name" == --dry-run ]] || { usage; exit 2; }
      [[ "$name" != --dry-run ]] || dry=1
      # Percorre os itens disponíveis, usando name como o elemento corrente de cada iteração.
      for name in "${profiles[@]}"; do register_one "$name" "$dry"; done
    fi ;;
  *) usage; exit 2 ;;
esac
