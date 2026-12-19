#!/bin/bash
set -euo pipefail
[[ $EUID == 0 && -f /etc/arbitr/install.json && -f /etc/arbitr/deploy_ed25519 ]] || { echo 'Требуется новая установка Арбитра с Deploy Key и sudo'; exit 1; }
umask 077
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
repo=/opt/arbitr/repository
git -C "$repo" fetch --no-tags --no-write-fetch-head origin refs/heads/main:refs/remotes/origin/main
git -C "$repo" show 27d7157f62af8ffafe797b012f73a09eb1dd6604:deploy/local_access.py > "$tmp/access.py"
echo "620501fcbff6fbf7d416985b312bdd37c734a40e8ea3a6ae2c0e1069c72cc137  $tmp/access.py" | sha256sum -c -
if [[ ! -f /etc/arbitr/install-profile.json ]]; then
  for unit in postgresql arbitr-helper arbitr nginx arbitr-updater; do
    printf '%s ' "$unit"
    systemctl is-active "$unit" || true
  done
  for path in /usr/local/bin/node /usr/local/bin/lego /opt/arbitr/current /etc/arbitr/app.env /opt/arbitr/updater; do
    if [[ ! -e "$path" ]]; then echo "Отсутствует $path"; fi
  done
fi
python3 -I "$tmp/access.py"
