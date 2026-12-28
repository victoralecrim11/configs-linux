#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/profile-policy.sh"
source "$ROOT/lib/php-dev.sh"
source "$ROOT/lib/dev.sh"
source "$ROOT/lib/flatpak-discover.sh"
source "$ROOT/lib/system-tools.sh"
source "$ROOT/lib/install-status.sh"
for DISTRO_BACKEND in debian ubuntu lmde mint cachyos pacman fedora dnf zypper; do
  packages="$(php_dev_packages)"
  grep -Fxq composer <<< "$packages"
  case "$DISTRO_BACKEND" in
    cachyos|pacman) grep -Fxq php-sqlite <<< "$packages"; grep -Fxq php-gd <<< "$packages" ;;
    fedora|dnf) grep -Fxq php-mysqlnd <<< "$packages"; grep -Fxq php-pecl-zip <<< "$packages" ;;
    zypper) grep -Fxq php8-mysql <<< "$packages"; grep -Fxq php8-sqlite <<< "$packages" ;;
    *) grep -Fxq php-mysql <<< "$packages"; grep -Fxq php-sqlite3 <<< "$packages" ;;
  esac
  for profile in premium dev full; do
    grep -Fxq composer <<< "$(install_status_packages "$profile" native-stack)"
  done
done
php() { php_dev_extensions | grep -Fvx pdo_mysql; }
composer() { :; }
[[ "$(php_dev_missing)" == php-ext-pdo_mysql ]]
php() { php_dev_extensions; }
[[ -z "$(php_dev_missing)" ]]
echo '[OK] PHP: catalogo, perfis e extensoes ausentes'
