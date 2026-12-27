#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/kde-dark.sh"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data" PATH="$tmp/bin:$PATH"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME/color-schemes" "$tmp/bin"
cat > "$tmp/bin/plasma-apply-colorscheme" <<'MOCK'
#!/bin/bash
printf '%s\n' "$1" >> "$HOME/calls"
printf '[General]\nColorScheme=%s\n[Colors:Window]\nBackgroundNormal=28,29,33\n' "$1" > "$XDG_CONFIG_HOME/kdeglobals" 
MOCK
cat > "$tmp/bin/kwriteconfig6" <<'MOCK'
#!/bin/bash
printf '%s\n' "$*" >> "$HOME/config-calls"
MOCK
mkdir -p "$HOME"
chmod +x "$tmp/bin/"*
printf '[Colors:Window]\nBackgroundNormal=28,29,33\n' > "$XDG_DATA_HOME/color-schemes/MochaTest.colors"
printf '[Colors:Window]\nBackgroundNormal=240,240,240\n' > "$XDG_DATA_HOME/color-schemes/LightTest.colors"
printf '[General]\nColorScheme=MochaTest\n' > "$XDG_CONFIG_HOME/kdeglobals"
kde_dark_mode "$XDG_CONFIG_HOME"
grep -Fxq MochaTest "$HOME/calls"
grep -q "key ColorScheme LinuxHybridPendingDark" "$HOME/config-calls"
# Already dark: no repeated CLI call.
kde_dark_mode "$XDG_CONFIG_HOME"
[[ "$(grep -c "^MochaTest$" "$HOME/calls")" == 1 ]]
printf '[General]\nColorScheme=LightTest\n[KDE]\nLookAndFeelPackage=org.kde.breeze.desktop\n' > "$XDG_CONFIG_HOME/kdeglobals"
printf '[Theme]\nname=breeze-light\n' > "$XDG_CONFIG_HOME/plasmarc"
kde_dark_mode "$XDG_CONFIG_HOME"
grep -Fxq BreezeDark "$HOME/calls"
grep -q 'LookAndFeelPackage org.kde.breezedark.desktop' "$HOME/config-calls"
grep -q 'key name default' "$HOME/config-calls"
grep -q 'breeze-classico) dock=off; colors=BreezeDark' "$ROOT/scripts/catalogo-visual-kde.sh"
echo '[OK] KDE: esquema escuro existente preservado, claro migrado, Breeze classico escuro'
