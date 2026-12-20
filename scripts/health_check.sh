#!/usr/bin/env bash
set -uo pipefail
URL="${HEALTH_URL:-http://127.0.0.1/health}"
LOG="${LOG_FILE:-/var/log/webapp/health_check.log}"
DISK_W="${DISK_WARN:-80}"; MEM_W="${MEM_WARN:-80}"; CPU_W="${CPU_WARN:-80}"
TS="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"; ST=0
mkdir -p "$(dirname "$LOG")" 2>/dev/null || LOG="/tmp/webapp_health.log"
log() { echo "${TS} [$1] $2" | tee -a "$LOG"; }

D=$(df -P / | awk 'NR==2{gsub("%","");print $5}')
[ "$D" -ge "$DISK_W" ] && { log WARN "Disk ${D}%"; ST=1; } || log OK "Disk ${D}%"

M=$(free | awk '/^Mem:/{printf "%.0f",($3/$2)*100}')
[ "$M" -ge "$MEM_W" ] && { log WARN "Mem ${M}%"; ST=1; } || log OK "Mem ${M}%"

read -r _ u1 n1 s1 i1 w1 q1 sq1 st1 _ < /proc/stat; sleep 1
read -r _ u2 n2 s2 i2 w2 q2 sq2 st2 _ < /proc/stat
I=$(( (i2+w2)-(i1+w1) ))
T=$(( (u2+n2+s2+i2+w2+q2+sq2+st2)-(u1+n1+s1+i1+w1+q1+sq1+st1) ))
C=$(( T>0 ? (100*(T-I))/T : 0 ))
[ "$C" -ge "$CPU_W" ] && { log WARN "CPU ${C}%"; ST=1; } || log OK "CPU ${C}%"

CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 "$URL" || echo "000")
[ "$CODE" -eq 200 ] && log OK "Health HTTP ${CODE}" || { log CRIT "Health HTTP ${CODE}"; ST=2; }
exit "$ST"
