#!/usr/bin/env bash
# Read Zeek notices and respond to the source IP.
#   alert mode (default): log what would be blocked, change nothing
#   block mode: add the source IP to the nftables blocklist, which expires on its own
set -uo pipefail
MODE="${RESPONSE_MODE:-alert}"
BLOCK_SECONDS="${BLOCK_SECONDS:-600}"
ALLOWLIST_FILE="${ALLOWLIST_FILE:-/responder/allowlist.txt}"
LOG="${ACTION_LOG:-/logs/response/actions.log}"
read -ra NOTICES <<< "${NOTICE_FILES:-/logs/it/notice.log /logs/ot/notice.log /logs/ai/notice.log}"

mkdir -p "$(dirname "$LOG")"
[ -s "$LOG" ] || printf 'time\tmode\taction\tip\treason\tduration_s\tdetected_at\tdelay_s\n' > "$LOG"

log_action() {  # action, ip, reason, duration, detection time (epoch or -)
  local now delay="-"
  now=$(date +%s.%N)
  [ "$5" != "-" ] && delay=$(awk -v a="$now" -v b="$5" 'BEGIN { printf "%.3f", a - b }')
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -d "@${now%.*}" '+%F %T')" \
    "$MODE" "$1" "$2" "$3" "$4" "$5" "$delay" | tee -a "$LOG"
}

allowlisted() {  # ip
  grep -v '^#' "$ALLOWLIST_FILE" | awk '{ print $1 }' | grep -qxF "$1"
}

handle() {  # detection time, notice type, source ip
  local ts="$1" note="$2" src="$3"
  [[ "$note" == Lab::* || "$note" == AI::* ]] || return 0
  [[ "$src" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || return 0

  if allowlisted "$src"; then
    log_action SKIPPED_ALLOWLIST "$src" "$note" 0 "$ts"
  elif [ "$MODE" != "block" ]; then
    log_action ALERT_ONLY "$src" "$note" 0 "$ts"
  elif nft add element inet lab blocklist "{ $src timeout ${BLOCK_SECONDS}s }"; then
    log_action BLOCKED "$src" "$note" "$BLOCK_SECONDS" "$ts"
  else
    log_action BLOCK_FAILED "$src" "$note" 0 "$ts"
  fi
}

# Column numbers in notice.log. Updated whenever a #fields header is read.
declare -A col=([ts]=1 [note]=11 [src]=14)

log_action STARTED - "block time ${BLOCK_SECONDS}s" 0 -
tail -n 0 -F "${NOTICES[@]}" 2>/dev/null | while IFS= read -r line; do
  case "$line" in
    '#fields'*)
      IFS=$'\t' read -ra names <<< "${line#*$'\t'}"
      for i in "${!names[@]}"; do col[${names[$i]}]=$((i + 1)); done
      continue ;;
    '#'* | '==>'* | '') continue ;;
  esac
  IFS=$'\t' read -ra f <<< "$line"
  handle "${f[col[ts] - 1]}" "${f[col[note] - 1]}" "${f[col[src] - 1]}"
done
