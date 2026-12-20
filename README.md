feat/add-readme
# STDE202 DevOps 1 — Web App Deployment

Flask web app deployed behind Nginx reverse proxy, managed by systemd (webapp user), hardened with SSH key login and UFW (22/80/443), monitored via 5-min cron health script, and automated with scripts/setup.sh.

## Setup (Ubuntu)
Run: chmod +x scripts/setup.sh scripts/health_check.sh && sudo ./scripts/setup.sh

## Endpoints
- / : Landing page
- /health : JSON health status (200 OK)
- /api/info : Runtime metadata
=======
# STDE202 DevOps 1 — Web Application Deployment & Infrastructure Project

Production-style Linux deployment of a Python Flask web application behind an **Nginx reverse proxy**, managed by **systemd** under a dedicated non-login service user (`webapp`), hardened with **SSH key-only authentication** and **UFW**, monitored via a timestamped shell health check script, and automated with an idempotent `setup.sh`.

## Architecture

```text
Internet Client (Browser / curl)
          |
          |  HTTP (80) / HTTPS (443)  [SSH (22) for admin only]
          v
+-----------------------------------------------------+
|  Ubuntu Linux Server                                |
|  +-----------------------------------------------+  |
|  | UFW Firewall (Allow: 22, 80, 443 | Deny rest) |  |
|  +-----------------------+-----------------------+  |
|                          v                          |
|  +-----------------------------------------------+  |
|  | Nginx Reverse Proxy (0.0.0.0:80)              |  |
|  +-----------------------+-----------------------+  |
|                          | proxy_pass 127.0.0.1:8000|
|                          v                          |
|  +-----------------------------------------------+  |
|  | Gunicorn + Flask App (systemd: webapp.service)|  |
|  | Runs as dedicated non-login user: webapp      |  |
|  +-----------------------------------------------+  |
|                                                     |
|  Cron (every 5 min) -> scripts/health_check.sh      |
|                     -> /var/log/webapp/health_check.log
+-----------------------------------------------------+
```

## Repository Structure

```text
devops-webapp-project/
├── app/
│   ├── app.py                  # Flask app (/, /health, /api/info)
│   └── requirements.txt        # Python dependencies
├── config/
│   ├── app.conf                # Non-secret configuration file
│   ├── nginx/webapp.conf       # Nginx reverse proxy config
│   ├── systemd/webapp.service  # systemd unit file
│   └── ssh/99-hardening.conf   # SSH hardening drop-in config
├── scripts/
│   ├── setup.sh                # Idempotent fresh-VM setup script
│   └── health_check.sh         # Disk, memory, CPU & /health monitor
├── docs/
│   ├── http_request_flow.md    # Network layers, DNS, IP explanation
│   ├── troubleshooting.md      # Break-and-fix runbook
│   └── git_workflow.md         # Branches, PRs, conflict & v1.0 tag guide
├── .env.example                # Environment variable template
├── .gitignore
└── README.md
```

## Quick Setup (Fresh Ubuntu 22.04 / 24.04 VM)

1. **Clone the repository:**
   ```bash
   git clone https://github.com/<your-username>/<your-repo>.git
   cd <your-repo>
   ```
2. **Run the automated setup script:**
   ```bash
   chmod +x scripts/setup.sh scripts/health_check.sh
   sudo ./scripts/setup.sh
   ```
3. **Enable SSH hardening (only AFTER verifying key-based SSH login works!):**
   ```bash
   sudo cp config/ssh/99-hardening.conf /etc/ssh/sshd_config.d/99-hardening.conf
   sudo sshd -t && sudo systemctl reload ssh
   ```

## Verification Commands

```bash
# Service status
systemctl status webapp.service nginx

# Listening ports
ss -tulpn

# HTTP & /health check
curl -i http://localhost/
curl -s http://localhost/health

# DNS & connectivity
ping -c 3 google.com
dig +short example.com

# Firewall rules
sudo ufw status verbose

# Run monitoring script manually
sudo /opt/webapp/scripts/health_check.sh
```

## Security Practices
- Runs application under a dedicated non-login system user (`webapp`) with restricted permissions (`750` on `/opt/webapp` and `/var/log/webapp`, `640` on `/etc/webapp/webapp.env`).
- Secrets and environment settings stay outside source control (`.env.example` committed; `.env` ignored).
- SSH password authentication and root login disabled via `/etc/ssh/sshd_config.d/99-hardening.conf`.
- UFW denies all inbound traffic by default, allowing only SSH (22), HTTP (80), and HTTPS (443). Backend port `8000` is bound strictly to `127.0.0.1`.

## Documentation
- [HTTP Request Flow](docs/http_request_flow.md)
- [Troubleshooting Write-Up](docs/troubleshooting.md)
- [Git Workflow Guide](docs/git_workflow.md)
 main
