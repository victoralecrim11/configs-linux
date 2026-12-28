#!/usr/bin/env bash
# Teste isolado do snapshot Cinnamon original e do rollback de falha.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/home" XDG_STATE_HOME="$tmp/state" XDG_CONFIG_HOME="$tmp/config"
export XDG_CURRENT_DESKTOP=X-Cinnamon XDG_SESSION_TYPE=x11 DISPLAY=:99 DBUS_SESSION_BUS_ADDRESS=fixture
export MOCK_DCONF="$tmp/live"
state="$XDG_STATE_HOME/linux-hybrid-v2/cinnamon"
mkdir -p "$tmp/bin" "$HOME" "$MOCK_DCONF" "$state/backup.original1" "$state/backup.last1" "$XDG_CONFIG_HOME/autostart"
export PATH="$tmp/bin:$PATH"
cat > "$tmp/bin/dconf" <<'SH'
#!/usr/bin/env bash
set -e
case "${*: -1}" in /org/cinnamon/) key=cinnamon;; /net/launchpad/plank/) key=plank;; *) exit 2;; esac
case "$1" in
dump) cat "$MOCK_DCONF/$key";;
reset) : > "$MOCK_DCONF/$key";;
load) value="$(cat)"; [[ "$value" != BROKEN ]] || exit 8
      printf '%s\n' "$value" > "$MOCK_DCONF/$key";;
*) exit 2;;
esac
SH
cat > "$tmp/bin/gsettings" <<'SH'
#!/usr/bin/env bash
[[ "$1" == list-keys && "$2" == org.cinnamon ]]
SH
chmod +x "$tmp/bin/"*
printf '%s\n' 'initial-cinnamon' > "$state/backup.original1/cinnamon"
printf '%s\n' 'initial-plank' > "$state/backup.original1/plank"
printf '%s\n' 'last-cinnamon' > "$state/backup.last1/cinnamon"
printf '%s\n' 'last-plank' > "$state/backup.last1/plank"
printf '%s\n' "$state/backup.original1" > "$state/original"
printf '%s\n' "$state/backup.last1" > "$state/last-backup"
printf '%s\n' 'current-cinnamon' > "$MOCK_DCONF/cinnamon"
printf '%s\n' 'current-plank' > "$MOCK_DCONF/plank"
printf '%s\n' managed > "$XDG_CONFIG_HOME/autostart/linux-hybrid-plank.desktop"
printf '%s\n' custom > "$state/current"
bash "$ROOT/install.sh" --restore-desktop --dry-run | grep -q SIMULACAO
[[ "$(cat "$MOCK_DCONF/cinnamon")" == current-cinnamon ]]
bash "$ROOT/install.sh" --restore-desktop
[[ "$(cat "$MOCK_DCONF/cinnamon")" == initial-cinnamon ]]
[[ "$(cat "$MOCK_DCONF/plank")" == initial-plank ]]
[[ ! -e "$XDG_CONFIG_HOME/autostart/linux-hybrid-plank.desktop" ]]
[[ ! -e "$state/current" ]]
[[ "$(cat "$state/original")" == "$state/backup.original1" ]]
# The restore created a recovery point. Restore it via the existing command.
bash "$ROOT/scripts/perfis-cinnamon.sh" restaurar
[[ "$(cat "$MOCK_DCONF/cinnamon")" == current-cinnamon ]]
[[ "$(cat "$MOCK_DCONF/plank")" == current-plank ]]
[[ "$(cat "$XDG_CONFIG_HOME/autostart/linux-hybrid-plank.desktop")" == managed ]]
[[ "$(cat "$state/current")" == custom ]]
# A corrupted dump must not leave the current data reset.
printf '%s\n' BROKEN > "$state/backup.original1/plank"
if bash "$ROOT/install.sh" --restore-desktop; then exit 1; fi
[[ "$(cat "$MOCK_DCONF/cinnamon")" == current-cinnamon ]]
[[ "$(cat "$MOCK_DCONF/plank")" == current-plank ]]
rm "$state/original"
if bash "$ROOT/install.sh" --restore-desktop; then exit 1; fi
[[ "$(cat "$MOCK_DCONF/cinnamon")" == current-cinnamon ]]
echo '[OK] Restauracao Cinnamon: original, ultimo, backup de seguranca, falha e ausencia de snapshot'
