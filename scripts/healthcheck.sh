#!/usr/bin/env bash
# Check lab health. Exit code 0 = healthy, 1 = at least one check failed.
cd "$(dirname "$0")/.." || exit 1
FAILED=0

report() {  # result code, description
  if [ "$1" -eq 0 ]; then echo "PASS  $2"; else echo "FAIL  $2"; FAILED=1; fi
}
can_connect() {  # container, address, port
  docker exec "$1" python -c "import socket; socket.create_connection(('$2', $3), 3).close()" >/dev/null 2>&1
}

echo "Health check: $(date '+%F %T %Z')"

for name in firewall plc hmi historian it-workstation zeek-it zeek-ot siteb-router siteb-plc hmi-siteb responder; do
  [ "$(docker inspect -f '{{.State.Running}}' "$name" 2>/dev/null)" = "true" ]
  report $? "container running: $name"
done

PORTS=$(docker ps --filter label=com.docker.compose.project=ot-lab --format '{{.Ports}}') \
  && ! grep -q -- '->' <<<"$PORTS"
report $? "no published ports"

docker exec firewall nft list chain inet lab forward 2>/dev/null | grep -q 'policy drop'
report $? "firewall default policy is DROP"

can_connect it-workstation 10.10.35.10 8080
report $? "IT workstation reaches historian :8080"
can_connect historian 10.10.20.10 502
report $? "historian reaches PLC :502"
can_connect hmi 10.10.20.10 502
report $? "HMI reaches PLC :502"

# Blocked paths only count as a pass if the container itself is running.
docker exec it-workstation true 2>/dev/null && ! can_connect it-workstation 10.10.20.10 502
report $? "IT workstation cannot reach PLC :502"
docker exec historian true 2>/dev/null && ! can_connect historian 1.1.1.1 443
report $? "historian cannot reach the internet"

LAST=$(docker exec firewall wg show wg0 latest-handshakes 2>/dev/null | awk '{print $2}')
[ -n "$LAST" ] && [ $(( $(date +%s) - LAST )) -lt 180 ]
report $? "WireGuard handshake in the last 3 minutes"
can_connect hmi-siteb 10.30.10.10 502
report $? "HMI-B reaches Site B PLC :502 through the tunnel"
docker exec siteb-plc true 2>/dev/null && ! can_connect siteb-plc 10.10.20.10 502
report $? "Site B PLC cannot reach main site PLC"

docker logs --tail 1 it-workstation 2>/dev/null | grep -q '"status": "ok"'
report $? "workstation receives current plant data"

for zone in it ot; do
  [ -n "$(find "logs/$zone/conn.log" -mmin -1 2>/dev/null)" ]
  report $? "Zeek $zone log updated in the last minute"
done

USED=$(df -P logs | awk 'NR == 2 { gsub("%", "", $5); print $5 }')
LOGS_MB=$(du -sm logs 2>/dev/null | cut -f1)
[ -n "$USED" ] && [ "$USED" -lt 90 ] && [ "${LOGS_MB:-0}" -lt 2048 ]
report $? "disk under 90% full (now ${USED:-?}%), logs under 2 GB (now ${LOGS_MB:-?} MB)"
for zone in it ot; do
  LOSS=$(docker exec "zeek-$zone" sh -c "zeek-cut percent_lost < capture_loss.log 2>/dev/null | tail -n 1")
  [ -n "$LOSS" ] && awk -v l="$LOSS" 'BEGIN { exit !(l < 5) }'
  report $? "Zeek $zone capture loss under 5% (last report ${LOSS:-none})"
done

if [ "$FAILED" -eq 0 ]; then echo "RESULT: healthy"; else echo "RESULT: needs attention"; fi
exit "$FAILED"
