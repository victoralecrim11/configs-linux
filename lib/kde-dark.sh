#!/usr/bin/env bash
# Inspeciona esquema de cores KDE e seleciona variante escura compatível apenas quando necessário.
# Preserve a verified dark scheme; otherwise use the Plasma-native dark scheme.
# The scheme and palette are applied together by plasma-apply-colorscheme.
# Lê uma chave de configuração KDE sem alterar o arquivo.
kde_config_value() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local file="$1" group="$2" key="$3"
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ -r "$file" ]] || return 0
  awk -v section="[$group]" -v wanted="$key" '
    /^\[/ { active=($0==section); next }
    active && index($0,wanted "=")==1 { sub(/^[^=]*=/,""); print; exit }
  ' "$file"
}
# Localiza o arquivo de esquema de cores KDE efetivamente disponível.
kde_scheme_file() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local name="$1" dir
  # Retorna cedo se a condição não permite continuar ou se o resultado já está disponível.
  [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._+-]*$ ]] || return 1
  # Percorre os itens disponíveis, usando dir como o elemento corrente de cada iteração.
  for dir in "${XDG_DATA_HOME:-$HOME/.local/share}/color-schemes" /usr/local/share/color-schemes /usr/share/color-schemes; do
    if [[ -r "$dir/$name.colors" ]]; then printf '%s\n' "$dir/$name.colors"; return 0; fi
  done
  return 1
}
# Classifica uma cor RGB pela luminância depois de validar seus componentes.
kde_rgb_dark() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local color="$1"
  awk -F, 'NF==3 && $1~/^[0-9]+$/ && $2~/^[0-9]+$/ && $3~/^[0-9]+$/ && $1<=255 && $2<=255 && $3<=255 && ($1*299+$2*587+$3*114)<128000 {ok=1} END{exit !ok}' <<< "$color"
}
# Decide se as cores relevantes do esquema são escuras.
kde_scheme_dark() {
  local file color
  file="$(kde_scheme_file "$1")" || return 1
  color="$(kde_config_value "$file" 'Colors:Window' BackgroundNormal)"
  kde_rgb_dark "$color"
}
# Mantém um esquema escuro existente ou aplica a alternativa escura compatível.
kde_dark_mode() {
  # Declara parâmetros e variáveis locais da etapa para não sobrescrever o estado do chamador.
  local config="${1:-${XDG_CONFIG_HOME:-$HOME/.config}}" scheme previous look shell
  scheme="$(kde_config_value "$config/kdeglobals" General ColorScheme)"
  previous="$scheme"
  if ! kde_scheme_dark "$scheme"; then scheme=BreezeDark; fi
  look="$(kde_config_value "$config/kdeglobals" KDE LookAndFeelPackage)"
  shell="$(kde_config_value "$config/plasmarc" Theme name)"
  # Update legacy Breeze Light snapshots without replacing a custom dark look.
  if [[ "$look" == org.kde.breeze.desktop ]]; then
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file "$config/kdeglobals" --group KDE --key LookAndFeelPackage org.kde.breezedark.desktop || return 1
  fi
  if [[ "$shell" == breeze-light || "$shell" == BreezeLight ]]; then
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file "$config/plasmarc" --group Theme --key name default || return 1
  fi
  # Confere se a dependência/componente já existe antes de escolher a próxima ação.
  if command -v plasma-apply-colorscheme >/dev/null 2>&1; then
    if [[ "$previous" == "$scheme" ]] && kde_rgb_dark "$(kde_config_value "$config/kdeglobals" "Colors:Window" BackgroundNormal)"; then
      printf '%s\n' "Tema escuro KDE ja ativo: $scheme"
      return 0
    fi
    # CLI deliberately skips an already-selected scheme, including snapshots
    # whose ColorScheme key is dark but whose inline palette is still light.
    if [[ "$previous" == "$scheme" ]]; then
      # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
      kwriteconfig6 --file "$config/kdeglobals" --group General --key ColorScheme LinuxHybridPendingDark || return 1
    fi
    if ! plasma-apply-colorscheme "$scheme"; then
      if [[ "$previous" == "$scheme" ]]; then
        # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
        kwriteconfig6 --file "$config/kdeglobals" --group General --key ColorScheme "$previous" || true
      fi
      return 1
    fi
    if ! kde_rgb_dark "$(kde_config_value "$config/kdeglobals" "Colors:Window" BackgroundNormal)"; then
      if [[ "$(kde_config_value "$config/kdeglobals" General ColorScheme)" == LinuxHybridPendingDark ]]; then
        # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
        kwriteconfig6 --file "$config/kdeglobals" --group General --key ColorScheme "$previous" || true
      fi
      printf '%s\n' "[AVISO] Paleta escura nao confirmada no kdeglobals." >&2
      return 1
    fi
  else
    # Escreve a chave no grupo e arquivo KDE indicados, em vez de substituir todo o arquivo.
    kwriteconfig6 --file "$config/kdeglobals" --group General --key ColorScheme "$scheme" || return 1
    printf '%s\n' "[AVISO] plasma-apply-colorscheme ausente; esquema salvo, atualizacao da paleta nao verificada." >&2
  fi
  printf '%s\n' "Tema escuro KDE: $scheme"
}
