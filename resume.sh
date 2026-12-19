#!/bin/bash
set -euo pipefail
exec </dev/tty
[[ $EUID == 0 && -f /etc/arbitr/install.json && -f /etc/arbitr/deploy_ed25519 ]] || { echo 'Не найдены параметры SSH-мастера или не указан sudo'; exit 1; }
repo=/opt/arbitr/repository
revision=8f32bfeaa3cf11b01d3f80db7b70ce50e11e7078
umask 077
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
log=$(mktemp /root/arbitr-resume.XXXXXXXX)
echo "Журнал установки $log"
for delay in 0 2 5; do
  sleep "$delay"
  if git -C "$repo" fetch --no-tags --no-write-fetch-head origin refs/heads/main:refs/remotes/origin/main; then break; fi
  if [[ $delay == 5 ]]; then exit 1; fi
done
git -C "$repo" merge-base --is-ancestor "$revision" refs/remotes/origin/main
git -C "$repo" archive "$revision" deploy | tar -xf - -C "$tmp"
umask 022
python3 -E -s -u "$tmp/deploy/resume_install.py" 2>&1 | tee -a "$log"
