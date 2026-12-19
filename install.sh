#!/bin/bash
set -euo pipefail
export LC_ALL=C.UTF-8
exec </dev/tty
[[ $EUID == 0 ]] || { echo 'Запустите через sudo'; exit 1; }
source /etc/os-release
[[ $ID == ubuntu && ( ${VERSION_ID:-} == 24.04 || ${VERSION_ID:-} == 26.04 ) ]] || { echo 'Нужна Ubuntu Server 24.04 или 26.04'; exit 1; }
if [[ -f /etc/arbitr/install.json && -f /etc/arbitr/deploy_ed25519 && -d /opt/arbitr/repository && ! -e /opt/arbitr/current && ! -e /etc/arbitr/app.env ]]; then
  echo 'Обнаружена прерванная установка. Проверяю возможность продолжения.'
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
  exit 0
fi
for path in /opt/arbitr /etc/arbitr /etc/nginx /etc/postgresql /etc/systemd/system/arbitr{,-app}.service; do
  if [[ -e $path || -L $path ]]; then echo "Обнаружен $path. Нужна чистая ВМ."; exit 1; fi
done
if ! command -v git || ! command -v ssh-keygen || ! command -v python3; then
  echo 'Для запуска нужны git, openssh-client, python3 и ca-certificates.'
  read -rp 'Установить пакеты? [да/нет] ' answer
  [[ $answer == да ]] || exit 1
  apt-get -o Acquire::Retries=3 update --error-on=any
  apt-get -o Acquire::Retries=3 install -y git openssh-client python3 ca-certificates
fi
umask 077
keys=/root/.arbitr-bootstrap
install -d -m 700 "$keys"
if [[ ! -f $keys/key ]]; then
  ssh-keygen -q -t ed25519 -N '' -C "arbitr-$(hostname)" -f "$keys/key"
fi
echo 'github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl' > "$keys/known_hosts"
echo 'Добавьте этот публичный ключ в https://github.com/Skull09rus/arbitr/settings/keys'
echo 'Выберите Add deploy key. Оставьте Allow write access выключенным.'
cat "$keys/key.pub"
repo=git@github.com:Skull09rus/arbitr.git
export GIT_SSH_COMMAND="ssh -F /dev/null -i $keys/key -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=10 -o ConnectionAttempts=3 -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$keys/known_hosts -o GlobalKnownHostsFile=/dev/null"
while true; do
  read -rp 'Enter — проверить доступ, q — выйти > ' answer
  [[ $answer != q ]] || exit 0
  if git ls-remote --exit-code "$repo" refs/heads/arbitr-releases >/dev/null; then break; fi
  echo 'Проверьте доступ к GitHub по SSH, ключ и наличие каталога релизов.'
done
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
git clone --quiet --depth 1 --single-branch --branch main "$repo" "$tmp/source"
unset GIT_SSH_COMMAND
umask 022
python3 -E -s "$tmp/source/deploy/ssh_wizard.py"
