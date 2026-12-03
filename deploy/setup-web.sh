#!/usr/bin/env bash
# Provision EC2 #1 "cascade-web" -- the public vulnerable web app.
# Run as root ON the web instance after copying the repo's web/ folder here.
# Usage:  sudo bash setup-web.sh <ASSETS_BASE_URL>
#   e.g.  sudo bash setup-web.sh https://cascade-mirror-assets-7f3a.s3.amazonaws.com
set -euo pipefail
ASSETS_BASE="${1:?pass the S3 assets base URL, e.g. https://<bucket>.s3.amazonaws.com}"
APP_DIR="/opt/cascade"
# source dir can be overridden (Terraform passes the uploaded copy); defaults to ../web
SRC_DIR="${2:-$(cd "$(dirname "$0")/../web" && pwd)}"

echo "[*] installing packages"
apt-get update -y
apt-get install -y python3-venv python3-pip nginx

echo "[*] deploying app to $APP_DIR"
mkdir -p "$APP_DIR"
cp -r "$SRC_DIR/." "$APP_DIR/"
cd "$APP_DIR"
python3 -m venv .venv
.venv/bin/pip install -q -r requirements.txt
.venv/bin/python -c "import app; app.init_db()"   # seed the db
chown -R www-data:www-data "$APP_DIR"

echo "[*] systemd service (gunicorn as www-data)"
cat > /etc/systemd/system/cascade.service <<EOF
[Unit]
Description=Cascade Mirror
After=network.target
[Service]
User=www-data
WorkingDirectory=$APP_DIR
Environment=ASSETS_BASE=$ASSETS_BASE
Environment=DB_PATH=$APP_DIR/cascade.db
ExecStart=$APP_DIR/.venv/bin/gunicorn -w 2 -b 127.0.0.1:8000 app:app
Restart=always
[Install]
WantedBy=multi-user.target
EOF

echo "[*] nginx reverse proxy on :80"
cat > /etc/nginx/sites-available/cascade <<'EOF'
server {
    listen 80 default_server;
    server_name _;
    location / {
        proxy_pass http://127.0.0.1:8000;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $remote_addr;
    }
}
EOF
ln -sf /etc/nginx/sites-available/cascade /etc/nginx/sites-enabled/cascade
rm -f /etc/nginx/sites-enabled/default

systemctl daemon-reload
systemctl enable --now cascade
systemctl restart nginx

echo "[+] web box ready -> http://<public-ip>/   (assets from $ASSETS_BASE)"
echo "[+] remember: IMDSv1 must stay ENABLED on this instance for the pivot stage."
