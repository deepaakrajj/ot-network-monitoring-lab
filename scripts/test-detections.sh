#!/usr/bin/env bash
# Lab-only test traffic for the three detections, then show notices.
# 1. Port scan from the IT laptop toward the PLC (firewall drops it).
# 2. A new device joins the OT network and writes the PLC setpoint.
#    It writes 50, the value already set, so the tank does not change.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
START=$(date +%s)
OUT=docs/evidence/03-detections.txt

echo "[1] Port scan: $(date '+%T')"
docker exec attacker nmap -sT -Pn -n --top-ports 50 -T4 --max-retries 1 10.10.20.10 | tail -n 3

echo "[2] Unknown device writes to PLC: $(date '+%T')"
docker run --rm --name rogue --network ot_net --ip 10.10.20.99 ot-lab-attacker python -c "
from pymodbus.client import ModbusTcpClient
c = ModbusTcpClient('10.10.20.10', port=502)
c.connect()
print(c.write_register(address=2, value=50, slave=1))
c.close()"

echo "Waiting 20 seconds for Zeek..."
sleep 20

show() {  # sensor container
  docker exec "$1" sh -c "test -f notice.log && zeek-cut -d ts note msg < notice.log" |
    awk -v s="$(date -d "@$START" '+%Y-%m-%dT%H:%M:%S')" '$1 >= s' || true
}
{
  echo "Detection test, $(date '+%F %T %Z')"
  echo "[IT sensor notices]"; show zeek-it
  echo "[OT sensor notices]"; show zeek-ot
} | tee "$OUT"
