#!/usr/bin/env bash
# 45-minute recording for the AI tests. Do not restart Zeek while it runs.
#  0-15 baseline | 15-20 normal | 20-25 exfil-1 | 25-28 gap
#  28-38 new device hmi-2 joins | 38-43 exfil-2 (hmi-2 still running) | 43-45 after
# Test traffic: the HMI sends 4 KB of random bytes every 10 s to a temporary
# staging host on the OT network. Nothing leaves the lab.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
U="${MINUTE:-60}"
OUT=docs/evidence/ai
mkdir -p "$OUT"
PERIODS="$OUT/periods.csv"
: > "$PERIODS"
mark() { echo "$1,$2,$(date +%s)" >> "$PERIODS"; echo "$(date '+%T') finished: $1"; }

docker rm -f staging hmi-2 >/dev/null 2>&1
docker run -d --rm --name staging --network ot_net --ip 10.10.20.50 ot-lab-ai python /ai/sink.py >/dev/null
docker cp ai/exfil.py hmi:/tmp/exfil.py
echo "$(date '+%T') recording started, about 45 minutes"

s=$(date +%s); sleep $((15 * U)); mark baseline "$s"
s=$(date +%s); sleep $((5 * U)); mark normal "$s"
s=$(date +%s); docker exec hmi python /tmp/exfil.py 10.10.20.50 $((5 * U)) $((U / 6)); mark exfil-1 "$s"
s=$(date +%s); sleep $((3 * U)); mark gap "$s"
docker run -d --rm --name hmi-2 --network ot_net --ip 10.10.20.22 ot-lab-device python hmi.py >/dev/null
s=$(date +%s); sleep $((10 * U)); mark new-device "$s"
s=$(date +%s); docker exec hmi python /tmp/exfil.py 10.10.20.50 $((5 * U)) $((U / 6)); mark exfil-2 "$s"
s=$(date +%s); sleep $((2 * U)); mark after "$s"

sleep 30   # let Zeek write the last connections
docker rm -f hmi-2 staging >/dev/null
for z in it ot; do
  cp "logs/$z/conn.log" "$OUT/$z-conn.log"
  cp "logs/$z/notice.log" "$OUT/$z-notice.log" 2>/dev/null || : > "$OUT/$z-notice.log"
done
echo "$(date '+%T') RECORDING DONE"
