#!/usr/bin/env bash
# Checks that run on every push (GitHub Actions) and can be run locally.
# Needs: shellcheck, python3 with numpy 2.1.3 and scikit-learn 1.5.2, cfn-lint, nft, docker.
cd "$(dirname "$0")/.." || exit 1
FAILED=0
check() {  # name, command...
  local name="$1"; shift
  if "$@" > /tmp/ci-check.log 2>&1; then echo "PASS  $name"
  else echo "FAIL  $name"; sed 's/^/      /' /tmp/ci-check.log | tail -n 20; FAILED=1; fi
}

shell_scripts() {
  shellcheck -S warning scripts/*.sh responder/*.sh wireguard/wg-up.sh aws/detect.sh
}

python_compiles() {
  python3 -m py_compile device/*.py ai/*.py email/*.py
}

email_verdicts() {
  # Expected results from docs/email.md, in file order.
  local got
  got=$(python3 -I email/check_headers.py email/samples/*.eml | awk '/^Verdict:/ { print $2 }' | paste -sd ' ')
  echo "got: $got"
  [ "$got" = "CLEAN SUSPICIOUS MALICIOUS-LIKELY CLEAN" ]
}

ai_results_reproduce() {
  # Rerun the AI experiment on the recorded logs and compare with the committed report.
  local d=docs/evidence/ai
  JITTER=0.05 python3 ai/detector.py experiment --conn "$d/ot-conn.log" "$d/it-conn.log" \
    --notice "$d/ot-notice.log" "$d/it-notice.log" --periods "$d/periods.csv" \
    --out /tmp/ai-report.json > /dev/null
  python3 - "$d/report-jitter0.05.json" /tmp/ai-report.json <<'PY'
import json, sys
old, new = (json.load(open(f)) for f in sys.argv[1:3])
keys = ["static", "rolling_naive", "rolling_excluding", "new_device"]
diff = [k for k in keys if old[k] != new[k]]
print("different:", diff or "none")
sys.exit(1 if diff else 0)
PY
}

compose_valid() {
  docker compose config --quiet
}

firewall_rules_valid() {
  local ns="ci-nft-$$"
  sudo ip netns add "$ns" && sudo ip netns exec "$ns" nft -c -f firewall/rules.nft \
    && sudo ip netns exec "$ns" nft -c -f siteb/rules.nft
  local result=$?
  sudo ip netns del "$ns"
  return $result
}

zeek_script_valid() {
  docker run --rm -v "$PWD/zeek:/zeek:ro" zeek/zeek:8.0 zeek -a /zeek/lab-detect.zeek
}

aws_template_valid() {
  cfn-lint aws/vpc-lab.yml
}

docs_complete() {
  AUDIT_SKIP_GIT=1 ./scripts/repo-audit.sh | tee /dev/stderr | grep -q 'RESULT: 0 problem(s)'
}

check "Shell scripts (ShellCheck)" shell_scripts
check "Python files compile" python_compiles
check "Email checker gives the documented verdicts" email_verdicts
check "AI experiment reproduces the committed results" ai_results_reproduce
check "Docker Compose file is valid" compose_valid
check "nftables rules are valid" firewall_rules_valid
check "Zeek detection script parses" zeek_script_valid
check "AWS template passes cfn-lint" aws_template_valid
check "Docs: screenshots, links, no secrets" docs_complete

if [ "$FAILED" -eq 0 ]; then echo "RESULT: all checks passed"; else echo "RESULT: some checks failed"; fi
exit "$FAILED"
