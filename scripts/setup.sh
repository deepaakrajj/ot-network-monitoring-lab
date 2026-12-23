#!/usr/bin/env bash
# One-command setup for a fresh clone. Safe to run again.
set -euo pipefail
cd "$(dirname "$0")/.." || exit 1

echo "[1/7] Checking tools"
for tool in docker git; do
  command -v "$tool" >/dev/null || { echo "Missing: $tool. See docs/deployment-guide.md"; exit 1; }
done
docker compose version >/dev/null 2>&1 || { echo "Missing: docker compose"; exit 1; }
docker info >/dev/null 2>&1 || { echo "Docker is not running or this user cannot use it"; exit 1; }

echo "[2/7] Checking for lab networks already in use"
if docker network ls --format '{{.Name}}' | grep -qxE 'it_net|dmz_net|ot_net|wan_net|siteb_net'; then
  echo "Lab networks already exist. If another copy of the lab is running, stop it there with: docker compose down"
  docker network ls --format '{{.Name}}' | grep -xE 'it_net|dmz_net|ot_net|wan_net|siteb_net'
  exit 1
fi

echo "[3/7] Creating log folders"
mkdir -p logs/it logs/ot logs/response logs/ai

echo "[4/7] Building images (first run needs internet, about 3-5 minutes)"
docker compose build -q
docker build -q -t ot-lab-ai ai >/dev/null

echo "[5/7] WireGuard keys"
if [ -f wireguard/firewall.key ] && [ -f wireguard/siteb.key ]; then
  echo "Keys already exist, keeping them"
else
  docker run --rm -e OWNER="$(id -u):$(id -g)" -v "$PWD/wireguard:/wireguard" ot-lab-firewall sh -c '
    umask 077
    for n in firewall siteb; do
      wg genkey > /wireguard/$n.key
      wg pubkey < /wireguard/$n.key > /wireguard/$n.pub
    done
    chown "$OWNER" /wireguard/*.key /wireguard/*.pub'
  echo "Keys created (not tracked by git)"
fi

echo "[6/7] Starting the lab"
docker compose up -d

echo "[7/7] Waiting 75 seconds for traffic, Zeek logs, and the first capture loss report"
sleep 75
./scripts/healthcheck.sh
