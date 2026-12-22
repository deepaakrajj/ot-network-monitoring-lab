#!/usr/bin/env bash
# Run in AWS CloudShell. Summarise Flow Logs and flag rejected Modbus (port 502) attempts.
set -euo pipefail
REGION=us-west-2
LOG=$(aws cloudformation describe-stacks --stack-name ot-lab --region "$REGION" \
  --query "Stacks[0].Outputs[?OutputKey=='LogGroup'].OutputValue" --output text)

records() {  # optional filter pattern
  aws logs filter-log-events --log-group-name "$LOG" --region "$REGION" ${1:+--filter-pattern "$1"} \
    --query 'events[].message' --output text | tr '\t' '\n' | grep -v '^$' || true
}

echo "Flow Logs summary, $(date -u '+%F %T UTC')"
echo "count  source -> destination:port  action"
records | awk '$4=="10.20.1.10" && $5=="10.20.2.10" { print $4" -> "$5":"$7"  "$13 }' | sort | uniq -c

echo
echo "DETECTION: rejected connections to Modbus port 502"
HITS=$(records '[version, account, eni, src, dst, srcport, dstport="502", protocol, packets, bytes, start, end, action="REJECT", status]' |
  awk '{ print $4" -> "$5":"$7 }' | sort | uniq -c)
if [ -n "$HITS" ]; then echo "ALERT"; echo "$HITS"; else echo "No rejected port 502 traffic found"; fi
