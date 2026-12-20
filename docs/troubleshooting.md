# Troubleshooting Log

## 1. Service Stopped (502 Bad Gateway)
- Fault: `sudo systemctl stop webapp.service`
- Diagnosis: `systemctl status webapp.service` showed inactive; `ss -tulpn | grep 8000` was empty.
- Fix: `sudo systemctl start webapp.service` (restored HTTP 200 OK).

## 2. Port 80 Blocked
- Fault: `sudo ufw deny 80/tcp`
- Diagnosis: `sudo ufw status numbered` showed `DENY IN 80/tcp`.
- Fix: `sudo ufw delete deny 80/tcp && sudo ufw allow 80/tcp && sudo ufw reload`.
