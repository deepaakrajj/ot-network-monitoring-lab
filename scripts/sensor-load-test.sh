#!/usr/bin/env bash
# Push 1.8 GB across the IT bridge between two temporary containers,
# then report how much of it Zeek missed.
set -euo pipefail
cd "$(dirname "$0")/.." || exit 1
LABEL="${1:-test}"
OUT="docs/evidence/02-capture-loss-$LABEL.txt"

docker compose stop zeek-it >/dev/null
rm -f logs/it/*.log
docker compose start zeek-it >/dev/null
sleep 5

docker run -d --rm --name load-server --network it_net --ip 10.10.40.200 ot-lab-device \
  sh -c "head -c 300000000 /dev/urandom > /tmp/big.bin && cd /tmp && exec python -m http.server 9000" >/dev/null
sleep 10
docker run --rm --network it_net --ip 10.10.40.201 ot-lab-device python -c "
import urllib.request
for i in range(6):
    urllib.request.urlopen('http://10.10.40.200:9000/big.bin').read()
print('6 downloads of 300 MB finished')"
docker rm -f load-server >/dev/null
echo "Waiting 70 seconds for Zeek's next loss report..."
sleep 70

{
  echo "Capture loss test: $LABEL, $(date '+%F %T %Z')"
  echo "Zeek command: $(docker inspect -f '{{join .Config.Cmd " "}}' zeek-it)"
  echo
  echo "[capture_loss.log] seconds, gaps, acks, percent_lost"
  docker exec zeek-it sh -c "zeek-cut ts_delta gaps acks percent_lost < capture_loss.log"
  echo
  echo "[stats.log] packets processed, packets dropped by kernel"
  docker exec zeek-it sh -c "zeek-cut pkts_proc pkts_dropped < stats.log"
  echo
  echo "[notice.log]"
  docker exec zeek-it sh -c "test -f notice.log && zeek-cut note msg < notice.log || echo none"
} | tee "$OUT"
