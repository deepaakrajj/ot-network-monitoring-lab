#!/usr/bin/env bash
# Live AI test: the detector scores each minute and the responder acts on its alerts.
# Two hosts send 4 KB every 10 s for 4 minutes, inside the lab:
#   HMI (allowlisted)  -> staging host 10.10.20.50 on OT
#   IT workstation     -> attacker container 10.10.40.66 on IT
cd "$(dirname "$0")/.." || exit 1
OUT=docs/evidence/ai/live-test.txt
BLOCK_TEST_SECONDS=300

reach() {  # container, address, port
  docker exec "$1" python -c "
import socket
try:
    socket.create_connection(('$2', $3), 3).close(); print('OPEN     $1 -> $2:$3')
except OSError as err:
    print('BLOCKED  $1 -> $2:$3 (%s)' % err)"
}

{
echo "Live AI test, $(date '+%F %T %Z')"

docker rm -f ai-detector staging >/dev/null 2>&1
docker run -d --name ai-detector \
  -v "$PWD/logs/it:/logs/it:ro" -v "$PWD/logs/ot:/logs/ot:ro" -v "$PWD/logs/ai:/logs/ai" \
  -v "$PWD/docs/evidence/ai:/data:ro" ot-lab-ai \
  python /ai/detector.py live --conn /logs/it/conn.log /logs/ot/conn.log \
    --train-conn /data/it-conn.log /data/ot-conn.log --periods /data/periods.csv \
    --alerts /logs/ai/notice.log >/dev/null
docker run -d --rm --name staging --network ot_net --ip 10.10.20.50 ot-lab-ai python /ai/sink.py >/dev/null
docker cp ai/sink.py attacker:/tmp/sink.py
docker exec -d attacker python /tmp/sink.py
docker cp ai/exfil.py hmi:/tmp/exfil.py
docker cp ai/exfil.py it-workstation:/tmp/exfil.py
RESPONSE_MODE=block BLOCK_SECONDS=$BLOCK_TEST_SECONDS docker compose up -d responder >/dev/null 2>&1
sleep 10
docker logs ai-detector | head -n 1
echo "Responder: $(tail -n 1 logs/response/actions.log)"

echo; echo "[1] Before"
reach it-workstation 10.10.35.10 8080

T0=$(date +%s)
echo; echo "[2] Test traffic started $(date '+%T')"
docker exec -d it-workstation python /tmp/exfil.py 10.10.40.66 240 10
docker exec -d hmi python /tmp/exfil.py 10.10.20.50 240 10
sleep 180

echo; echo "[3] During, $(date '+%T')"
reach it-workstation 10.10.35.10 8080
docker logs --since 30s hmi 2>&1 | tail -n 1
docker exec firewall nft list set inet lab blocklist | grep elements || echo "blocklist empty"
sleep 70

echo; echo "[4] AI alerts"
docker logs ai-detector 2>&1 | grep ANOMALY || echo "no anomalies"
echo; echo "[5] Responder actions on AI alerts"
grep 'AI::Anomaly' logs/response/actions.log | tail -n 6
echo; echo "[6] Timing"
awk -F'\t' -v t0="$T0" '$5 == "AI::Anomaly" && !seen[$4]++ {
  printf "%-12s first AI alert %.0f s after start, responder %s %.3f s later\n", $4, $7 - t0, $3, $8 }' logs/response/actions.log

echo; echo "[7] Clean up"
docker exec responder /responder/unblock.sh 10.10.40.10 "end of AI live test"
docker rm -f ai-detector staging >/dev/null
docker restart attacker >/dev/null
RESPONSE_MODE=alert docker compose up -d responder >/dev/null 2>&1
sleep 5
reach it-workstation 10.10.35.10 8080
./scripts/healthcheck.sh | tail -n 1
} | tee "$OUT"
