#!/bin/bash
# Injects the deploy pubkey + root flag at runtime (no secrets baked in image).
set -e

install -d -m700 -o deploy -g deploy /home/deploy/.ssh
echo "${DEPLOY_PUBKEY:?DEPLOY_PUBKEY not set}" > /home/deploy/.ssh/authorized_keys
chown deploy:deploy /home/deploy/.ssh/authorized_keys
chmod 600 /home/deploy/.ssh/authorized_keys

echo "${ROOT_FLAG:-NOFLAG}" > /root/root.txt
chmod 600 /root/root.txt

service cron start
exec /usr/sbin/sshd -D -e
