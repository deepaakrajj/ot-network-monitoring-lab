#!/usr/bin/env bash
# Record task times in docs/deployment-plan.md
#   ./scripts/plan.sh start "B. Sensor tuning" 45   -> target in minutes
#   ./scripts/plan.sh finish B "reason if missed"
set -euo pipefail
cd "$(dirname "$0")/.." || exit 1
FILE=docs/deployment-plan.md
NOW=$(date '+%F %H:%M')

case "$1" in
  start)
    printf '| %s | %s min | %s | | |\n' "$2" "$3" "$NOW" >> "$FILE"
    echo "Started: $2 at $NOW, target $3 min" ;;
  finish)
    LINE=$(grep -n "^| $2\. " "$FILE" | tail -n 1 | cut -d: -f1)
    [ -n "$LINE" ] || { echo "No task starting with $2." >&2; exit 1; }
    ROW=$(sed -n "${LINE}p" "$FILE")
    TARGET=$(echo "$ROW" | awk -F'|' '{gsub(/[^0-9]/,"",$3); print $3}')
    START=$(echo "$ROW" | awk -F'|' '{gsub(/^ +| +$/,"",$4); print $4}')
    MINUTES=$(( ($(date +%s) - $(date -d "$START" +%s)) / 60 ))
    if [ "$MINUTES" -le "$TARGET" ]; then RESULT="Met ($MINUTES min)"
    else RESULT="Missed ($MINUTES min): ${3:-reason not given}"; fi
    NEW=$(echo "$ROW" | awk -F'|' -v f="$NOW" -v r="$RESULT" 'BEGIN{OFS="|"} {$5=" " f " "; $6=" " r " "; print}')
    sed -i "${LINE}s#.*#${NEW//#/\\#}#" "$FILE"
    echo "$NEW" ;;
  *) echo "Usage: plan.sh start NAME TARGET_MIN | finish LETTER [reason]" >&2; exit 1 ;;
esac
