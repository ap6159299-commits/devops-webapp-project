#!/usr/bin/env bash
# STDE202 DevOps WebApp - Demonstration Launcher
# Read-only service checks plus a health-monitoring run.
# Does not install packages, change firewall rules, or restart services.

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FAILED=0

green() { printf '\033[32m[PASS]\033[0m %s\n' "$1"; }
red()   { printf '\033[31m[FAIL]\033[0m %s\n' "$1"; }
blue()  { printf '\n\033[34m===== %s =====\033[0m\n' "$1"; }

check_service() {
    local service="$1"
    if systemctl is-active --quiet "$service"; then
        green "$service service is running"
    else
        red "$service service is not running"
        FAILED=1
    fi
}

check_url() {
    local description="$1"
    local url="$2"
    local code

    code="$(curl -sS -o /dev/null -w '%{http_code}' \
        --connect-timeout 3 --max-time 5 "$url" 2>/dev/null || true)"

    if [[ "$code" == "200" ]]; then
        green "$description returned HTTP 200"
    else
        red "$description returned HTTP ${code:-000}"
        FAILED=1
    fi
}

echo "=========================================="
echo " STDE202 DEVOPS WEB APPLICATION DEMO"
echo "=========================================="
echo "Project: $ROOT"
echo "Date:    $(date)"
echo "Host:    $(hostname)"

blue "1. REQUIRED SERVICES"
check_service webapp
check_service nginx

blue "2. APPLICATION ENDPOINTS"
check_url "Gunicorn direct /health" "http://127.0.0.1:8000/health"
check_url "Nginx /" "http://127.0.0.1/"
check_url "Nginx /health" "http://127.0.0.1/health"
check_url "Nginx /api/info" "http://127.0.0.1/api/info"

blue "3. DEDICATED SERVICE USER"
if id webapp >/dev/null 2>&1; then
    green "Dedicated webapp user exists"
else
    red "Dedicated webapp user does not exist"
    FAILED=1
fi

blue "4. SYSTEM RESOURCES"
echo "--- Disk usage ---"
df -h /
echo "--- Memory usage ---"
free -h
echo "--- Listening TCP ports (80 and 8000) ---"
if ! ss -tuln | grep -E ':(80|8000)[[:space:]]'; then
    echo "No matching listening ports found."
fi

blue "5. AUTOMATED HEALTH MONITORING"
if [[ -x "$ROOT/scripts/health_check.sh" ]]; then
    if HEALTH_URL="http://127.0.0.1/health" \
       LOG_FILE="/tmp/stde202-health-check.log" \
       "$ROOT/scripts/health_check.sh"; then
        green "Health monitoring script completed without alerts"
    else
        red "Health monitoring reported an alert or failure (see messages above)"
        FAILED=1
    fi
else
    red "scripts/health_check.sh is missing or not executable"
    FAILED=1
fi

blue "6. DEMONSTRATION RESULT"
if [[ "$FAILED" -eq 0 ]]; then
    green "ALL DEMONSTRATION CHECKS PASSED"
else
    red "ONE OR MORE CHECKS FAILED - REVIEW OUTPUT ABOVE"
fi

echo
echo "Monitoring log: /tmp/stde202-health-check.log"
echo "=========================================="

exit "$FAILED"
