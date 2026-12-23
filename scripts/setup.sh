#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
U="webapp"; A="/opt/webapp"; E="/etc/webapp"; L="/var/log/webapp"

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y python3 python3-venv python3-pip nginx ufw curl dnsutils cron

id "$U" &>/dev/null || useradd --system --no-create-home --shell /usr/sbin/nologin "$U"
mkdir -p "$A/app" "$A/config" "$A/scripts" "$E" "$L"
cp -r "$ROOT/app/"* "$A/app/"
cp "$ROOT/config/app.conf" "$A/config/app.conf"
cp "$ROOT/scripts/health_check.sh" "$A/scripts/health_check.sh"
chmod 755 "$A/scripts/health_check.sh"
chown -R "$U:$U" "$A" "$L"; chmod 750 "$A" "$L"

[ -f "$E/webapp.env" ] || cp "$ROOT/.env.example" "$E/webapp.env"
chown root:"$U" "$E/webapp.env"; chmod 640 "$E/webapp.env"

[ -d "$A/venv" ] || python3 -m venv "$A/venv"
"$A/venv/bin/pip" install -q -r "$A/app/requirements.txt"
chown -R "$U:$U" "$A/venv"

cp "$ROOT/config/systemd/webapp.service" /etc/systemd/system/webapp.service
systemctl daemon-reload && systemctl enable --now webapp.service && systemctl restart webapp.service

cp "$ROOT/config/nginx/webapp.conf" /etc/nginx/sites-available/webapp
ln -sf /etc/nginx/sites-available/webapp /etc/nginx/sites-enabled/webapp
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl enable --now nginx && systemctl reload-or-restart nginx

ufw default deny incoming && ufw default allow outgoing
ufw allow OpenSSH && ufw allow 80/tcp && ufw allow 443/tcp
ufw --force enable

echo "*/5 * * * * root $A/scripts/health_check.sh >/dev/null 2>&1" > /etc/cron.d/webapp-health-check
chmod 644 /etc/cron.d/webapp-health-check
sleep 2; "$A/scripts/health_check.sh" || true
echo "SETUP COMPLETE!"
