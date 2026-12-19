#!/bin/bash
set -euo pipefail
[[ $EUID == 0 && -f /etc/arbitr/install.json && -f /etc/arbitr/deploy_ed25519 ]] || { echo 'Требуется новая установка Арбитра с Deploy Key и sudo'; exit 1; }
umask 077
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
repo=/opt/arbitr/repository
git -C "$repo" fetch --no-tags --no-write-fetch-head origin refs/heads/main:refs/remotes/origin/main
git -C "$repo" show a238aac3ed05d3142a7fa75a6d5bf2df089c0601:deploy/local_access.py > "$tmp/access.py"
echo "af567337c4a5ad828799a938e81bb8034f754a112b89b12402f7a2d44fca60d4  $tmp/access.py" | sha256sum -c -
python3 -I "$tmp/access.py"
