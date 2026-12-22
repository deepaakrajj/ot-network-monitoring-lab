# Deployment guide

## Before you start
- Docker with Compose installed and running
- Subnets 10.10.20.0/24, 10.10.35.0/24, and 10.10.40.0/24 not in use: `ip route | grep '10\.10\.'` prints nothing
- Internet access for the first build only

## Deploy
```bash
git clone https://github.com/deepaakrajj/ot-network-monitoring-lab.git
cd ot-network-monitoring-lab
mkdir -p logs/it logs/ot
docker compose up -d --build
```
Wait one minute, then verify:
```bash
./scripts/healthcheck.sh
```

## Change a firewall rule
1. Edit `firewall/rules.nft`.
2. Run `docker compose up -d --build firewall`. Traffic between zones stops for a few seconds.
3. Run `./scripts/test-firewall.sh` and `./scripts/healthcheck.sh`.
4. Commit the change.

## Roll back a firewall rule
```bash
git checkout -- firewall/rules.nft    # discards uncommitted edits
docker compose up -d --build firewall
./scripts/healthcheck.sh
```

## Stop
```bash
docker compose down
```
Zeek logs stay in `logs/`.
