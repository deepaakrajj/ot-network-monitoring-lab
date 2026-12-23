#!/usr/bin/env bash
# Response tests: alert-only, active block with timing, expiry, allowlist, manual unblock.
# Test traffic stays inside the lab: a port scan from the IT laptop toward the PLC.
cd "$(dirname "$0")/.." || exit 1
OUT=docs/evidence/05-response.txt
BLOCK_TEST_SECONDS=30

reach() {  # container, address, port
  docker exec "$1" python -c "
import socket
try:
    socket.create_connection(('$2', $3), 3).close(); print('OPEN     $1 -> $2:$3')
except OSError as err:
    print('BLOCKED  $1 -> $2:$3 (%s)' % err)"
}
mode() {  # alert|block, block seconds
  RESPONSE_MODE=$1 BLOCK_SECONDS=$2 docker compose up -d responder >/dev/null 2>&1
  sleep 5
}
fresh_sensor() {  # restart Zeek so its 10-minute alert suppression starts over
  docker compose restart zeek-it >/dev/null
  sleep 8
}
scan() {
  docker exec attacker nmap -sT -Pn -n --top-ports 50 -T4 --max-retries 1 10.10.20.10 >/dev/null
}
last_action() { tail -n 1 logs/response/actions.log; }
blocklist() { docker exec firewall nft list set inet lab blocklist | grep elements || echo "blocklist empty"; }

{
echo "Response test, $(date '+%F %T %Z')"
echo "Action log columns: time, mode, action, ip, reason, duration_s, detected_at, delay_s"

echo; echo "[1] Alert-only mode"
mode alert 600
fresh_sensor
reach attacker 10.10.35.10 8080
scan; sleep 5
last_action
blocklist
reach attacker 10.10.35.10 8080

echo; echo "[2] Active block mode, $BLOCK_TEST_SECONDS second block"
mode block "$BLOCK_TEST_SECONDS"
fresh_sensor
T0=$(date +%s.%N)
scan; sleep 5
last_action
awk -F'\t' -v t0="$T0" '$3 == "BLOCKED" { b = $7 + $8 } END { printf "Scan start to block: %.2f s\n", b - t0 }' logs/response/actions.log
blocklist
reach attacker 10.10.35.10 8080
reach it-workstation 10.10.35.10 8080
echo "-- Normal Modbus polling during the block"
docker logs --since 15s hmi 2>&1 | tail -n 2
docker logs --since 15s hmi-siteb 2>&1 | tail -n 1
docker logs --tail 1 it-workstation

echo; echo "[3] Block expiry"
sleep "$BLOCK_TEST_SECONDS"
blocklist
reach attacker 10.10.35.10 8080

echo; echo "[4] Allowlisted HMI sends a Modbus write (value already set)"
docker compose restart zeek-ot >/dev/null; sleep 8
docker exec hmi python -c "
from pymodbus.client import ModbusTcpClient
c = ModbusTcpClient('10.10.20.10', port=502)
c.connect()
c.write_register(address=2, value=50, slave=1)
c.close()"
sleep 5
last_action
blocklist

echo; echo "[5] Manual unblock"
mode block 600
fresh_sensor
scan; sleep 5
last_action
reach attacker 10.10.35.10 8080
docker exec responder /responder/unblock.sh 10.10.40.66 "test: scan was planned"
blocklist
reach attacker 10.10.35.10 8080

echo; echo "[6] Back to alert-only (default)"
mode alert 600
last_action
} | tee "$OUT"
