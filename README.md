# STDE202 DevOps 1 — Production-Style Linux Web App Deployment

[https://img.shields.io/badge/OS-Ubuntu%2022.04%20%7C%2024.04%20LTS-E95420?logo=ubuntu&logoColor=white]
[https://img.shields.io/badge/Python-3.x-3776AB?logo=python&logoColor=white]
[https://img.shields.io/badge/Flask-3.1.0-000000?logo=flask&logoColor=white]
[https://img.shields.io/badge/WSGI-Gunicorn%2023-499848?logo=gunicorn&logoColor=white]
[https://img.shields.io/badge/Proxy-Nginx-009639?logo=nginx&logoColor=white]
[https://img.shields.io/badge/Firewall-UFW%20%7C%20SSH%20Key--Only-1F2937]
[https://img.shields.io/badge/Release-v1.0-blue]

End-to-end Linux deployment of a Python Flask web application behind an **Nginx reverse proxy**, managed by **systemd** under a dedicated non-login service user (`webapp`), hardened with **SSH key-only authentication** and **UFW**, monitored with a threshold-aware Bash health check via **cron**, and provisioned reproducibly with an idempotent `setup.sh`.

> Built for **Vijaybhoomi University — DevOps 1 (STDE202)** End Term Practical Assessment.

---

## Table of Contents

- [Architecture](#architecture)
- [Tech Stack](#tech-stack)
- [Repository Structure](#repository-structure)
- [API Endpoints](#api-endpoints)
- [Configuration & Environment Precedence](#configuration--environment-precedence)
- [Quick Start (Fresh VM)](#quick-start-fresh-vm)
- [Monitoring & Cron](#monitoring--cron)
- [Verification & Ops Cheat Sheet](#verification--ops-cheat-sheet)
- [Security Hardening](#security-hardening)
- [Troubleshooting](#troubleshooting)
- [Documentation](#documentation)

---

## Architecture

```text
Internet Client (Browser / curl)
          │
          │  HTTP (80) / HTTPS (443)   [SSH (22) — admin key-only]
          ▼
┌──────────────────────────────────────────────────────────┐
│ Ubuntu Linux Host                                        │
│ ┌──────────────────────────────────────────────────────┐ │
│ │ UFW Firewall   (Allow: 22, 80, 443 | Deny rest)      │ │
│ └─────────────────────────┬────────────────────────────┘ │
│                           ▼                              │
│ ┌──────────────────────────────────────────────────────┐ │
│ │ Nginx Reverse Proxy (0.0.0.0:80)                     │ │
│ │ • Security headers  • Dedicated access/error logs    │ │
│ └─────────────────────────┬────────────────────────────┘ │
│                           │ proxy_pass [http://127.0.0.1:8000](http://127.0.0.1:8000)
│                           ▼                              │
│ ┌──────────────────────────────────────────────────────┐ │
│ │ Gunicorn (2 workers) + Flask App                     │ │
│ │ • systemd unit: webapp.service                       │ │
│ │ • Service user: webapp (nologin, non-root)           │ │
│ └──────────────────────────────────────────────────────┘ │
│                                                          │
│ Cron (*/5 * * * *) ──► /opt/webapp/scripts/health_check.sh
│                    ──► /var/log/webapp/health_check.log  │
└──────────────────────────────────────────────────────────┘
```

**Network isolation:** Gunicorn binds strictly to loopback (`127.0.0.1:8000`). Direct external access to port `8000` is unreachable both at the socket layer and at the UFW firewall layer.

---

## Tech Stack

| Layer | Technology | Role |
| --- | --- | --- |
| Operating System | Ubuntu 22.04 / 24.04 LTS | Target Linux server |
| Application | Python 3, Flask 3.1.0 | Serves `/`, `/health`, and `/api/info` |
| WSGI Server | Gunicorn 23.0.0 | Multi-worker production app server (`--workers 2`) |
| Process Manager | `systemd` (`webapp.service`) | Auto-start on boot, auto-restart (`Restart=always`), sandboxing |
| Reverse Proxy | Nginx | Public port `80` ingress, headers, timeouts, access/error logging |
| Firewall | UFW | Default-deny inbound; allows SSH (`22`), HTTP (`80`), HTTPS (`443`) |
| SSH Hardening | OpenSSH drop-in config | Key-only login, root login & password auth disabled |
| Automation & Monitoring | Bash (`setup.sh`, `health_check.sh`) + `cron` | Idempotent provisioning and 5-minute resource/endpoint checks |

---

## Repository Structure

```text
devops-webapp-project/
├── app/
│   ├── app.py                  # Flask application (/, /health, /api/info)
│   └── requirements.txt        # Pinned Python dependencies
├── config/
│   ├── app.conf                # Non-secret app settings & alert thresholds
│   ├── nginx/
│   │   └── webapp.conf         # Nginx reverse proxy site config
│   ├── systemd/
│   │   └── webapp.service      # systemd service unit for Gunicorn
│   └── ssh/
│       └── 99-hardening.conf   # OpenSSH hardening drop-in config
├── scripts/
│   ├── setup.sh                # Idempotent fresh-VM provisioning script
│   └── health_check.sh         # Disk, memory, CPU & /health monitor
├── docs/
│   ├── http_request_flow.md    # End-to-end request lifecycle (DNS → App)
│   ├── troubleshooting.md      # Break-and-fix diagnostic runbook
│   └── git_workflow.md         # Branches, PRs, merge conflict & tagging guide
├── .env.example                # Environment variable template (no secrets)
├── .gitignore                  # Excludes venvs, .env, keys, logs, IDE files
└── README.md
```

---

## API Endpoints

| Method | Path | Response | Purpose |
| --- | --- | --- | --- |
| `GET` | `/` | `200 OK` (`text/html`) | Landing page showing service name, environment, host, and UTC time |
| `GET` | `/health` | `200 OK` (`application/json`) | Liveness endpoint polled by `health_check.sh` |
| `GET` | `/api/info` | `200 OK` (`application/json`) | Non-sensitive runtime metadata |

Example `/health` response:
```json
{
  "service": "STDE202-DevOps-WebApp",
  "status": "ok",
  "timestamp": "2026-12-23T12:00:00.000000+00:00",
  "version": "1.0.0"
}
```

---

## Configuration & Environment Precedence

No runtime settings or secrets are hard-coded inside `app/app.py` or `scripts/health_check.sh`:

1. **Environment variables** (highest priority) — loaded from `/etc/webapp/webapp.env` (`chmod 640`, `root:webapp`)
2. **Configuration file** — `/opt/webapp/config/app.conf` (`[app]` and `[thresholds]` sections)
3. **Built-in safe defaults** (lowest priority)

| Variable | Config Key (`app.conf`) | Default | Description |
| --- | --- | --- | --- |
| `APP_NAME` | `[app] name` | `STDE202-DevOps-WebApp` | Display name in UI & JSON responses |
| `APP_ENV` | `[app] env` | `production` | Runtime environment label |
| `APP_VERSION` | `[app] version` | `1.0.0` | Application version |
| `APP_HOST` | `[app] host` | `127.0.0.1` | Gunicorn bind address (loopback only) |
| `APP_PORT` | `[app] port` | `8000` | Gunicorn bind port |
| `LOG_LEVEL` | `[app] log_level` | `INFO` | Python logging verbosity |
| `DISK_WARN` | `[thresholds] disk_warn_percent` | `80` | Disk alert threshold (%) |
| `MEM_WARN` | `[thresholds] memory_warn_percent` | `80` | Memory alert threshold (%) |
| `CPU_WARN` | `[thresholds] cpu_warn_percent` | `80` | CPU alert threshold (%) |

---

## Quick Start (Fresh VM)

> **Prerequisites:** Ubuntu 22.04 or 24.04 LTS server with `sudo` access and outbound internet for `apt-get` and `pip`.

### 1. Clone the repository
```bash
git clone [https://github.com/ap6159299-commits/devops-webapp-project.git](https://github.com/ap6159299-commits/devops-webapp-project.git)
cd devops-webapp-project
```

### 2. Provision the server
```bash
chmod +x scripts/setup.sh scripts/health_check.sh
sudo ./scripts/setup.sh
```
`setup.sh` is **idempotent** and performs these 8 stages:
1. Installs `python3`, `python3-venv`, `python3-pip`, `nginx`, `ufw`, `curl`, `dnsutils`, and `cron`.
2. Creates non-login service user `webapp` (`/usr/sbin/nologin`, no home directory).
3. Sets up `/opt/webapp`, `/etc/webapp`, and `/var/log/webapp` with least-privilege ownership and permissions.
4. Builds the Python virtual environment and installs pinned packages from `app/requirements.txt`.
5. Installs, enables, and starts `webapp.service` under `systemd`.
6. Configures, validates (`nginx -t`), enables, and reloads/restarts Nginx.
7. Configures and enables UFW (`deny incoming`, allow `OpenSSH`, `80/tcp`, `443/tcp`).
8. Registers `/etc/cron.d/webapp-health-check` (runs every 5 minutes) and executes an initial health check.

### 3. Enable SSH hardening
> **Warning:** Confirm key-based SSH login works in a **second terminal** before applying this drop-in so you don't lock yourself out.

```bash
sudo cp config/ssh/99-hardening.conf /etc/ssh/sshd_config.d/99-hardening.conf
sudo sshd -t && sudo systemctl reload ssh
```

---

## Monitoring & Cron

`scripts/health_check.sh` checks:
- **Disk usage** on `/` via `df -P /`
- **Memory usage** via `free`
- **CPU usage** via a 1-second `/proc/stat` delta
- **Application liveness** via `curl` against `http://127.0.0.1/health`

Results are appended with UTC ISO-8601 timestamps to `/var/log/webapp/health_check.log` (automatically falling back to `/tmp/webapp_health_check.log` if executed by a non-root user without write permission).

| Exit Code | Meaning |
| --- | --- |
| `0` | All resource checks and `/health` passed |
| `1` | One or more resource thresholds (disk / memory / CPU) breached (`WARNING`) |
| `2` | `/health` endpoint failed or timed out (`CRITICAL`) |

Run manually or tail logs:
```bash
sudo /opt/webapp/scripts/health_check.sh
tail -n 20 /var/log/webapp/health_check.log
```

---

## Verification & Ops Cheat Sheet

```bash
# Service health & recent logs
systemctl status webapp.service nginx
sudo journalctl -u webapp.service -n 30 --no-pager

# Confirm ports (80 public, 8000 loopback only)
ss -tulpn | grep -E ':(22|80|8000)\b'

# Validate HTTP & /health through Nginx
curl -i http://localhost/
curl -s http://localhost/health | python3 -m json.tool
curl -s http://localhost/api/info | python3 -m json.tool

# Check DNS & network reachability
ping -c 3 google.com
dig +short example.com

# Inspect firewall & Nginx config
sudo ufw status verbose
sudo nginx -t
sudo tail -n 20 /var/log/nginx/webapp_error.log
```

---

## Security Hardening

- **Least-privilege user:** Application runs under `webapp` (`--system --no-create-home --shell /usr/sbin/nologin`).
- **Strict file permissions:**
  - `/opt/webapp` and `/var/log/webapp` → `750` (`webapp:webapp`)
  - `/etc/webapp/webapp.env` → `640` (`root:webapp`)
  - `/opt/webapp/config/app.conf` → `644` (`webapp:webapp`)
- **systemd sandboxing:** `NoNewPrivileges=true` and `PrivateTmp=true` enabled on `webapp.service`.
- **Secrets hygiene:** `.env`, private keys (`*.pem`, `*.key`, `id_rsa*`, `id_ed25519*`), and logs are excluded via `.gitignore`.
- **SSH hardening:** `PasswordAuthentication no`, `KbdInteractiveAuthentication no`, `PermitRootLogin no`, `PermitEmptyPasswords no`, `MaxAuthTries 3`, `X11Forwarding no`.
- **HTTP security headers:** `X-Frame-Options`, `X-Content-Type-Options`, and `Referrer-Policy` configured in Nginx.
- **Minimal attack surface:** UFW denies all inbound traffic except ports `22`, `80`, and `443`; Gunicorn listens only on `127.0.0.1:8000`.

---

## Troubleshooting

Common failure scenarios documented in [docs/troubleshooting.md](docs/troubleshooting.md):

| Symptom | Likely Cause | First Diagnostic Command |
| --- | --- | --- |
| `HTTP 502 Bad Gateway` | `webapp.service` stopped or crashed | `systemctl status webapp.service` & `ss -tulpn \| grep 8000` |
| External timeout on port `80` (works on `127.0.0.1`) | UFW blocking inbound `80/tcp` | `sudo ufw status numbered` |
| Nginx fails to reload | Config syntax error | `sudo nginx -t` |
| `health_check.sh` exit code `2` | `/health` unreachable or slow | `curl -v http://127.0.0.1/health` |

---

## Documentation

- [HTTP Request Flow](docs/http_request_flow.md) — Network layers (L2–L7), DNS resolution, TCP handshake, IP routing, UFW, Nginx, and Gunicorn.
- [Troubleshooting Write-Up](docs/troubleshooting.md) — Deliberate fault injection (stopped backend & blocked HTTP port), diagnosis, fix, and verification.
- [Git Workflow Guide](docs/git_workflow.md) — Commit strategy, feature branches, pull requests, merge conflict resolution, and `v1.0` tagging.
