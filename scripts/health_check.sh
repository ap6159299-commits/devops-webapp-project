#!/usr/bin/env bash
# Health check script for STDE202 DevOps WebApp
# Checks disk usage, memory usage, CPU usage, and HTTP /health endpoint.
# Reads default warning thresholds from config/app.conf (overridable via env vars).

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEFAULT_CONF="/opt/webapp/config/app.conf"
if [[ ! -f "$DEFAULT_CONF" && -f "${SCRIPT_DIR}/../config/app.conf" ]]; then
    DEFAULT_CONF="${SCRIPT_DIR}/../config/app.conf"
fi
CONFIG_FILE="${CONFIG_FILE:-$DEFAULT_CONF}"

# Helper to read numeric threshold from [thresholds] section of app.conf
read_threshold() {
    local key="$1"
    local fallback="$2"
    local val=""
    if [[ -f "$CONFIG_FILE" ]]; then
        val=$(awk -F'=' -v k="$key" '
            /^[[:space:]]*\[thresholds\][[:space:]]*$/ { in_section=1; next }
            /^[[:space:]]*\[/ { in_section=0 }
            in_section {
                lhs=$1; gsub(/^[[:space:]]+|[[:space:]]+$/, "", lhs)
                if (lhs == k) {
                    rhs=$2; gsub(/^[[:space:]]+|[[:space:]]+$/, "", rhs)
                    print rhs; exit
                }
            }
        ' "$CONFIG_FILE")
    fi
    if [[ "$val" =~ ^[0-9]+$ ]]; then
        echo "$val"
    else
        echo "$fallback"
    fi
}

# Configurable settings (env var > config/app.conf > default 80)
HEALTH_URL="${HEALTH_URL:-http://127.0.0.1/health}"
LOG_FILE="${LOG_FILE:-/var/log/webapp/health_check.log}"
DISK_WARN="${DISK_WARN:-$(read_threshold disk_warn_percent 80)}"
MEM_WARN="${MEM_WARN:-$(read_threshold memory_warn_percent 80)}"
CPU_WARN="${CPU_WARN:-$(read_threshold cpu_warn_percent 80)}"

TIMESTAMP="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
STATUS=0

# Ensure log directory exists (fall back to /tmp if non-root lacks permission)
LOG_DIR="$(dirname "$LOG_FILE")"
if ! mkdir -p "$LOG_DIR" 2>/dev/null || ! touch "$LOG_FILE" 2>/dev/null; then
    LOG_FILE="/tmp/webapp_health_check.log"
fi

log() {
    local level="$1"
    local message="$2"
    echo "${TIMESTAMP} [${level}] ${message}" | tee -a "$LOG_FILE"
}

# 1. Disk usage check (root filesystem /)
DISK_USED=$(df -P / | awk 'NR==2 {gsub("%",""); print $5}')
if [[ "$DISK_USED" =~ ^[0-9]+$ && "$DISK_USED" -ge "$DISK_WARN" ]]; then
    log "WARNING" "Disk usage high: ${DISK_USED}% (threshold: ${DISK_WARN}%)"
    STATUS=1
else
    log "OK" "Disk usage: ${DISK_USED}% (threshold: ${DISK_WARN}%)"
fi

# 2. Memory usage check
MEM_USED=$(free | awk '/^Mem:/ {printf "%.0f", ($3/$2)*100}')
if [[ "$MEM_USED" =~ ^[0-9]+$ && "$MEM_USED" -ge "$MEM_WARN" ]]; then
    log "WARNING" "Memory usage high: ${MEM_USED}% (threshold: ${MEM_WARN}%)"
    STATUS=1
else
    log "OK" "Memory usage: ${MEM_USED}% (threshold: ${MEM_WARN}%)"
fi

# 3. CPU usage check (1-second sample via /proc/stat)
read -r _ u1 n1 s1 i1 w1 irq1 sirq1 st1 _ < /proc/stat
sleep 1
read -r _ u2 n2 s2 i2 w2 irq2 sirq2 st2 _ < /proc/stat
IDLE_DELTA=$(( (i2 + w2) - (i1 + w1) ))
TOTAL_DELTA=$(( (u2+n2+s2+i2+w2+irq2+sirq2+st2) - (u1+n1+s1+i1+w1+irq1+sirq1+st1) ))
if [[ "$TOTAL_DELTA" -gt 0 ]]; then
    CPU_USED=$(( (100 * (TOTAL_DELTA - IDLE_DELTA)) / TOTAL_DELTA ))
else
    CPU_USED=0
fi

if [[ "$CPU_USED" -ge "$CPU_WARN" ]]; then
    log "WARNING" "CPU usage high: ${CPU_USED}% (threshold: ${CPU_WARN}%)"
    STATUS=1
else
    log "OK" "CPU usage: ${CPU_USED}% (threshold: ${CPU_WARN}%)"
fi

# 4. Application /health endpoint check
HTTP_CODE="$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 "$HEALTH_URL" || true)"
HTTP_CODE="${HTTP_CODE:-000}"
if [[ "$HTTP_CODE" == "200" ]]; then
    log "OK" "Health endpoint (${HEALTH_URL}) returned HTTP ${HTTP_CODE}"
else
    log "CRITICAL" "Health endpoint (${HEALTH_URL}) failed with HTTP ${HTTP_CODE}"
    STATUS=2
fi

if [[ "$STATUS" -eq 0 ]]; then
    log "SUMMARY" "All checks passed."
else
    log "SUMMARY" "One or more checks triggered alerts (exit code ${STATUS})."
fi

exit "$STATUS"
