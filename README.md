# STDE202 DevOps 1 — Web App Deployment

Flask web app deployed behind Nginx reverse proxy, managed by systemd (webapp user), hardened with SSH key login and UFW (22/80/443), monitored via 5-min cron health script, and automated with scripts/setup.sh.

## Setup (Ubuntu)
Run: chmod +x scripts/setup.sh scripts/health_check.sh && sudo ./scripts/setup.sh

## Endpoints
- / : Landing page
- /health : JSON health status (200 OK)
- /api/info : Runtime metadata
