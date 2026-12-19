#!/bin/bash
set -euo pipefail
export LC_ALL=C.UTF-8
exec </dev/tty
[[ $EUID == 0 ]] || { echo 'Запустите через sudo'; exit 1; }
source /etc/os-release
[[ $ID == ubuntu && ( ${VERSION_ID:-} == 24.04 || ${VERSION_ID:-} == 26.04 ) ]] || { echo 'Нужна Ubuntu Server 24.04 или 26.04'; exit 1; }
for path in /opt/arbitr /etc/arbitr /etc/nginx /etc/postgresql /etc/systemd/system/arbitr{,-app}.service; do
  if [[ -e $path || -L $path ]]; then echo "Обнаружен $path. Нужна чистая ВМ."; exit 1; fi
done
if ! command -v git || ! command -v ssh-keygen || ! command -v python3; then
  echo 'Для запуска нужны git, openssh-client, python3 и ca-certificates.'
  read -rp 'Установить пакеты? [да/нет] ' answer
  [[ $answer == да ]] || exit 1
  apt-get update
  apt-get install -y git openssh-client python3 ca-certificates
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
export GIT_SSH_COMMAND="ssh -F /dev/null -i $keys/key -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=15 -o StrictHostKeyChecking=yes -o UserKnownHostsFile=$keys/known_hosts -o GlobalKnownHostsFile=/dev/null"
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
