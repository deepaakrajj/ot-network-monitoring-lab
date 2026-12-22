#!/usr/bin/env bash
# Remove an IP from the blocklist by hand.
# Usage: docker exec responder /responder/unblock.sh <ip> "<reason>"
set -uo pipefail
IP="${1:?Usage: unblock.sh <ip> <reason>}"
REASON="${2:-manual unblock}"
LOG="${ACTION_LOG:-/logs/response/actions.log}"
[[ "$IP" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Not an IPv4 address: $IP" >&2; exit 1; }

if nft delete element inet lab blocklist "{ $IP }" 2>/dev/null; then RESULT=UNBLOCKED; else RESULT=NOT_IN_BLOCKLIST; fi
printf '%s\tmanual\t%s\t%s\t%s\t0\t-\t-\n' "$(date '+%F %T')" "$RESULT" "$IP" "$REASON" | tee -a "$LOG"
