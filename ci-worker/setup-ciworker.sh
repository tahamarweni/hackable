#!/usr/bin/env bash
# Provision EC2 #2 "ci-worker" -- the internal pivot + privesc box.
# Run as root ON the ci-worker instance after copying ci-worker-deploy.pub here.
# Usage:  sudo bash setup-ciworker.sh /path/to/ci-worker-deploy.pub
set -euo pipefail
PUBKEY_FILE="${1:?pass the path to ci-worker-deploy.pub}"

echo "[*] creating low-priv user 'deploy' (the foothold on this box)"
id deploy &>/dev/null || useradd -m -s /bin/bash deploy
install -d -m700 -o deploy -g deploy /home/deploy/.ssh
cat "$PUBKEY_FILE" > /home/deploy/.ssh/authorized_keys
chown deploy:deploy /home/deploy/.ssh/authorized_keys
chmod 600 /home/deploy/.ssh/authorized_keys

echo "[*] planting root flag"
echo "TMLH{r00t_0n_ci_w0rker_privesc_complete}" > /root/root.txt
chmod 600 /root/root.txt

# ---------------------------------------------------------------------------
# PRIVESC VECTOR (primary): root cron runs a WORLD-WRITABLE script every minute.
# deploy can overwrite /opt/cascade/sync.sh -> code runs as root.
# ---------------------------------------------------------------------------
echo "[*] planting privesc vector: world-writable root cron script"
mkdir -p /opt/cascade
cat > /opt/cascade/sync.sh <<'EOF'
#!/bin/bash
# cascade package-sync heartbeat (runs as root via cron)
echo "[$(date -u)] sync ok" >> /var/log/cascade-sync.log
EOF
chmod 777 /opt/cascade/sync.sh          # <-- the mistake: world-writable
cat > /etc/cron.d/cascade-sync <<'EOF'
* * * * * root /opt/cascade/sync.sh
EOF
chmod 644 /etc/cron.d/cascade-sync
touch /var/log/cascade-sync.log && chmod 666 /var/log/cascade-sync.log

# ---------------------------------------------------------------------------
# PRIVESC VECTOR (alt / low-hanging fruit): sudo NOPASSWD on tar (GTFOBins).
# Leave it so students can find a second path.  Comment out to make it harder.
# ---------------------------------------------------------------------------
echo "[*] planting alt privesc vector: sudo NOPASSWD tar"
echo 'deploy ALL=(root) NOPASSWD: /usr/bin/tar' > /etc/sudoers.d/deploy-ci
chmod 440 /etc/sudoers.d/deploy-ci

# a believable breadcrumb in deploy's home
cat > /home/deploy/notes.txt <<'EOF'
build runner box. package sync cron handles mirror refresh.
ask mreynolds before touching /opt/cascade.
EOF
chown deploy:deploy /home/deploy/notes.txt

echo
echo "[+] ci-worker ready."
echo "    foothold : ssh deploy@<ci-worker-ip>  (using ci-worker-deploy key)"
echo "    privesc  : overwrite /opt/cascade/sync.sh  OR  sudo tar (GTFOBins)"
echo "    flag     : /root/root.txt"
