#!/usr/bin/env bash
# Collect everything the lab knows about one IP address, for alert triage.
# Usage: ./scripts/investigate.sh <ip> [minutes back, default 60]
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
IP="${1:?Usage: investigate.sh <ip> [minutes]}"
MINUTES="${2:-60}"
[[ "$IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Not an IPv4 address: $IP" >&2; exit 1; }
SINCE=$(( $(date +%s) - MINUTES * 60 ))

zeek() {  # sensor, log, fields: rows from the last MINUTES that involve IP
  # Read the live log plus logs rotated in the last hours (not yet compressed).
  docker exec "zeek-$1" sh -c "cat ${2%.log}.*.log $2 2>/dev/null | zeek-cut ts $3" 2>/dev/null |
    awk -F'\t' -v ip="$IP" -v since="$SINCE" '$1 >= since { for (i = 2; i <= NF; i++) if ($i == ip || index($i, " " ip " ")) { print; next } }'
}

echo "Investigation of $IP, last $MINUTES minutes, $(date '+%F %T %Z')"

echo; echo "[1] Known device?"
if grep -qF "$IP," zeek/lab-detect.zeek; then grep -F "$IP," zeek/lab-detect.zeek | sed 's/^ */    /'
else echo "    Not in known_devices"; fi
grep -v '^#' responder/allowlist.txt | awk -v ip="$IP" '$1 == ip { print "    Allowlisted: " $0 }'

echo; echo "[2] Alerts (Zeek rules and AI)"
for s in it ot; do zeek "$s" notice.log "note msg src" | sed "s/^/    $s  /"; done
awk -F'\t' -v ip="$IP" -v since="$SINCE" '$14 == ip && $1 >= since { print "    ai  " $1 "  " $11 "  " $12 }' logs/ai/notice.log 2>/dev/null

echo; echo "[3] Connections: count, source, destination, port, service, state"
for s in it ot; do
  zeek "$s" conn.log "id.orig_h id.resp_h id.resp_p service conn_state" |
    cut -f2- | sort | uniq -c | sort -rn | head -n 15 | sed "s/^/    $s /"
done

echo; echo "[4] Modbus commands: count, source, destination, function, request or response"
zeek ot modbus.log "id.orig_h id.resp_h func pdu_type" | cut -f2- | sort | uniq -c | sed 's/^/   /'

echo; echo "[5] Responder actions (last 10 entries, any time, UTC)"
awk -F'\t' -v ip="$IP" '$4 == ip' logs/response/actions.log 2>/dev/null | tail -n 10 | sed 's/^/    /'

echo; echo "[6] Blocked right now?"
docker exec firewall nft list set inet lab blocklist 2>/dev/null | grep -qF "$IP" \
  && echo "    YES: $(docker exec firewall nft list set inet lab blocklist | grep -oE "${IP}[^,}]*")" \
  || echo "    No"
