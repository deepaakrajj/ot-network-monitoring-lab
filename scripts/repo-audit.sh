#!/usr/bin/env bash
# Check the repo before sharing: missing screenshots and evidence, broken links, secrets, unpushed work.
# Optional: AWS_ACCOUNT_ID=<number> ./scripts/repo-audit.sh also checks that the account number is not in the repo.
cd "$(dirname "$0")/.." || exit 1
PROBLEMS=0
problem() { echo "PROBLEM  $1"; PROBLEMS=$((PROBLEMS + 1)); }
SELF=':(exclude)scripts/repo-audit.sh'

echo "== 1. Expected screenshots"
for s in 01-networks-purdue 01-root-cause-iptables 01-isolation-fixed 02-modbus-traffic \
         03-it-dmz-ot-path 04-zeek-ot-logs 05-baseline 08-firewall-before-after 10-healthcheck \
         11-nftables 02-capture-loss-before 02-capture-loss-after 03-detections 03-false-positive \
         03-tuned 04b-siteb 05-response 06-email 07-aws-stack 07-aws-flowlogs 07-aws-flowlogs-run1 \
         08-ai-jitter0 08-ai-fixed 08-ai-live 09-healthcheck 10-clean-install 12-investigate; do
  if ls docs/screenshots/"$s"*.png >/dev/null 2>&1; then echo "ok       $s"; else problem "missing screenshot $s"; fi
done

echo; echo "== 2. Files linked or named in Markdown"
grep -rhoE '(docs/(screenshots|evidence)/[A-Za-z0-9_./-]+|\]\([^)#: ]+\))' --include='*.md' . |
  sed -E 's/^\]\(//; s/\)$//' | sort -u | while read -r ref; do
    for base in . docs docs/customer; do [ -e "$base/$ref" ] && continue 2; done
    echo "PROBLEM  broken reference: $ref"
  done | tee /tmp/audit-refs.txt
PROBLEMS=$((PROBLEMS + $(grep -c PROBLEM /tmp/audit-refs.txt)))
[ -s /tmp/audit-refs.txt ] || echo "ok       all references found"

echo; echo "== 3. Secrets"
git ls-files | grep -E '\.(key|pem)$|\.env$' && problem "secret-like file tracked by git" || echo "ok       no key files tracked"
git grep -lE 'PRIVATE KEY|aws_secret_access_key|AKIA[0-9A-Z]{16}' -- . "$SELF" && problem "secret-like text in repo" || echo "ok       no secret text found"
if [ -n "${AWS_ACCOUNT_ID:-}" ]; then
  git grep -l "$AWS_ACCOUNT_ID" -- . "$SELF" && problem "AWS account number in repo" || echo "ok       no AWS account number"
else
  echo "skip     set AWS_ACCOUNT_ID to check for the account number"
fi

echo; echo "== 4. Git"
if [ -n "${AUDIT_SKIP_GIT:-}" ]; then echo "skip     git checks (CI)"; else
[ -z "$(git status --porcelain)" ] && echo "ok       nothing uncommitted" || { git status --short; problem "uncommitted changes"; }
git fetch -q origin 2>/dev/null
AHEAD=$(git rev-list --count origin/main..main 2>/dev/null || echo "?")
[ "$AHEAD" = "0" ] && echo "ok       everything pushed" || problem "$AHEAD commit(s) not pushed"
fi

echo; echo "== 5. Big files (over 5 MB)"
BIG=$(git ls-files -z | xargs -0 du -k 2>/dev/null | awk '$1 > 5120 { print }')
[ -z "$BIG" ] && echo "ok       none" || { echo "$BIG"; problem "large files tracked"; }

echo; echo "RESULT: $PROBLEMS problem(s)"
