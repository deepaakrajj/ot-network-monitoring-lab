#!/usr/bin/env bash
# Record normal traffic with fresh Zeek logs, then summarize it.
set -euo pipefail
cd "$(dirname "$0")/.." || exit 1
SECONDS_TO_RECORD="${1:-300}"
OUT=docs/evidence/05-baseline.txt
mkdir -p docs/evidence

cut_log() {  # sensor, log file, fields
  docker run --rm -v "$PWD/logs/$1:/logs:ro" zeek/zeek:8.0 \
    sh -c "test -f /logs/$2 && zeek-cut $3 < /logs/$2 | sort | uniq -c || echo '  none'"
}

docker compose stop zeek-it zeek-ot
rm -f logs/it/*.log logs/ot/*.log
docker compose start zeek-it zeek-ot
START=$(date '+%F %T %Z')
echo "Recording for $SECONDS_TO_RECORD seconds..."
sleep "$SECONDS_TO_RECORD"
docker compose stop zeek-it zeek-ot
END=$(date '+%F %T %Z')

{
  echo "Baseline of normal traffic"
  echo "Start: $START"
  echo "End:   $END"
  echo
  echo "[IT sensor] count, source, destination, port, protocol, service"
  cut_log it conn.log "id.orig_h id.resp_h id.resp_p proto service"
  echo
  echo "[OT sensor] count, source, destination, port, protocol, service"
  cut_log ot conn.log "id.orig_h id.resp_h id.resp_p proto service"
  echo
  echo "[OT sensor] count, source, destination, Modbus function, type"
  cut_log ot modbus.log "id.orig_h id.resp_h func pdu_type"
} > "$OUT"

docker compose start zeek-it zeek-ot
echo
cat "$OUT"
