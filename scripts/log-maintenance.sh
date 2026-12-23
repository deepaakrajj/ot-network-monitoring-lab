#!/usr/bin/env bash
# Compress rotated Zeek logs and delete old ones.
# Usage: ./scripts/log-maintenance.sh [days to keep, default 7]
# Runs inside a container so it can handle files that Zeek wrote as root.
set -euo pipefail
cd "$(dirname "$0")/.." || exit 1
KEEP_DAYS="${1:-7}"
[[ "$KEEP_DAYS" =~ ^[0-9]+$ ]] || { echo "Days must be a number" >&2; exit 1; }

docker run --rm -e KEEP_DAYS="$KEEP_DAYS" -v "$PWD/logs:/logs" zeek/zeek:8.0 sh -c '
  echo "Before: $(du -sh /logs | cut -f1)"
  # Rotated files are named like conn.2026-12-22-18-00-00.log. The live conn.log is never touched.
  for f in $(find /logs/it /logs/ot -name "*.20[0-9][0-9]-*.log" -mmin +5); do
    gzip -f "$f" && echo "Compressed ${f#/logs/}"
  done
  find /logs/it /logs/ot -name "*.log.gz" -mtime +"$KEEP_DAYS" -print -delete | sed "s|^/logs/|Deleted |"
  echo "After:  $(du -sh /logs | cut -f1)"
  echo "Kept: rotated logs from the last $KEEP_DAYS days"
'
