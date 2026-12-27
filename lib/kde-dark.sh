#!/usr/bin/env bash
# Preserve a verified dark scheme; otherwise use the Plasma-native dark scheme.
# The scheme and palette are applied together by plasma-apply-colorscheme.
kde_config_value() {
  local file="$1" group="$2" key="$3"
  [[ -r "$file" ]] || return 0
  awk -v section="[$group]" -v wanted="$key" '
    /^\[/ { active=($0==section); next }
    active && index($0,wanted "=")==1 { sub(/^[^=]*=/,""); print; exit }
  ' "$file"
}
kde_scheme_file() {
  local name="$1" dir
  [[ "$name" =~ ^[A-Za-z0-9][A-Za-z0-9._+-]*$ ]] || return 1
  for dir in "${XDG_DATA_HOME:-$HOME/.local/share}/color-schemes" /usr/local/share/color-schemes /usr/share/color-schemes; do
    if [[ -r "$dir/$name.colors" ]]; then printf '%s\n' "$dir/$name.colors"; return 0; fi
  done
  return 1
}
kde_rgb_dark() {
  local color="$1"
  awk -F, 'NF==3 && $1~/^[0-9]+$/ && $2~/^[0-9]+$/ && $3~/^[0-9]+$/ && $1<=255 && $2<=255 && $3<=255 && ($1*299+$2*587+$3*114)<128000 {ok=1} END{exit !ok}' <<< "$color"
}
kde_scheme_dark() {
  local file color
  file="$(kde_scheme_file "$1")" || return 1
  color="$(kde_config_value "$file" 'Colors:Window' BackgroundNormal)"
  kde_rgb_dark "$color"
}
kde_dark_mode() {
  local config="${1:-${XDG_CONFIG_HOME:-$HOME/.config}}" scheme previous look shell
  scheme="$(kde_config_value "$config/kdeglobals" General ColorScheme)"
  previous="$scheme"
  if ! kde_scheme_dark "$scheme"; then scheme=BreezeDark; fi
  look="$(kde_config_value "$config/kdeglobals" KDE LookAndFeelPackage)"
  shell="$(kde_config_value "$config/plasmarc" Theme name)"
  # Update legacy Breeze Light snapshots without replacing a custom dark look.
  if [[ "$look" == org.kde.breeze.desktop ]]; then
    kwriteconfig6 --file "$config/kdeglobals" --group KDE --key LookAndFeelPackage org.kde.breezedark.desktop || return 1
  fi
  if [[ "$shell" == breeze-light || "$shell" == BreezeLight ]]; then
    kwriteconfig6 --file "$config/plasmarc" --group Theme --key name default || return 1
  fi
  if command -v plasma-apply-colorscheme >/dev/null 2>&1; then
    if [[ "$previous" == "$scheme" ]] && kde_rgb_dark "$(kde_config_value "$config/kdeglobals" "Colors:Window" BackgroundNormal)"; then
      printf '%s\n' "Tema escuro KDE ja ativo: $scheme"
      return 0
    fi
    # CLI deliberately skips an already-selected scheme, including snapshots
    # whose ColorScheme key is dark but whose inline palette is still light.
    if [[ "$previous" == "$scheme" ]]; then
      kwriteconfig6 --file "$config/kdeglobals" --group General --key ColorScheme LinuxHybridPendingDark || return 1
    fi
    if ! plasma-apply-colorscheme "$scheme"; then
      if [[ "$previous" == "$scheme" ]]; then
        kwriteconfig6 --file "$config/kdeglobals" --group General --key ColorScheme "$previous" || true
      fi
      return 1
    fi
    if ! kde_rgb_dark "$(kde_config_value "$config/kdeglobals" "Colors:Window" BackgroundNormal)"; then
      if [[ "$(kde_config_value "$config/kdeglobals" General ColorScheme)" == LinuxHybridPendingDark ]]; then
        kwriteconfig6 --file "$config/kdeglobals" --group General --key ColorScheme "$previous" || true
      fi
      printf '%s\n' "[AVISO] Paleta escura nao confirmada no kdeglobals." >&2
      return 1
    fi
  else
    kwriteconfig6 --file "$config/kdeglobals" --group General --key ColorScheme "$scheme" || return 1
    printf '%s\n' "[AVISO] plasma-apply-colorscheme ausente; esquema salvo, atualizacao da paleta nao verificada." >&2
  fi
  printf '%s\n' "Tema escuro KDE: $scheme"
}
