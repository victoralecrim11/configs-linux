#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/lib/php-dev.sh"
source "$ROOT/lib/install-status.sh"
for DISTRO_BACKEND in debian ubuntu lmde mint cachyos fedora; do
  packages="$(php_dev_packages)"
  grep -Fxq composer <<< "$packages"
  case "$DISTRO_BACKEND" in
    cachyos) grep -Fxq php-sqlite <<< "$packages"; grep -Fxq php-gd <<< "$packages" ;;
    fedora) grep -Fxq php-mysqlnd <<< "$packages"; grep -Fxq php-pecl-zip <<< "$packages" ;;
    *) grep -Fxq php-mysql <<< "$packages"; grep -Fxq php-sqlite3 <<< "$packages" ;;
  esac
  for profile in premium dev full; do
    grep -Fxq composer <<< "$(install_status_packages "$profile")"
  done
done
php() { php_dev_extensions | grep -Fvx pdo_mysql; }
composer() { :; }
[[ "$(php_dev_missing)" == php-ext-pdo_mysql ]]
php() { php_dev_extensions; }
[[ -z "$(php_dev_missing)" ]]
echo '[OK] PHP: catalogo, perfis e extensoes ausentes'
