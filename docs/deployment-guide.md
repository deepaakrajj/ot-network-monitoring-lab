# Deployment guide

## Before you start

| Need | Check with |
|---|---|
| Linux shell (Ubuntu on WSL2 or Linux) | `uname -a` |
| Docker with Compose, usable without sudo | `docker compose version` and `docker ps` |
| Git | `git --version` |
| About 5 GB free disk | `df -h .` |
| Internet for the first build only | |
| Subnets 10.10.20.0/24, 10.10.35.0/24, 10.10.40.0/24, 10.30.10.0/24, 192.0.2.0/24 not in use | `ip route` |

On Windows with Docker Desktop: Settings → Resources → WSL integration → turn on your Ubuntu distribution.

## Deploy

```bash
git clone https://github.com/deepaakrajj/ot-network-monitoring-lab.git
cd ot-network-monitoring-lab
./scripts/setup.sh
```

The script checks tools, builds images, creates WireGuard keys, starts 12 containers, waits 75 seconds, and runs the health check. Expected end: `RESULT: healthy` with 27 passed checks.

No ports are published. The lab has no internet access once running.

## Run the tests

| Test | Command | Time |
|---|---|---|
| Firewall paths | `./scripts/test-firewall.sh` | 15 s |
| Detections | `./scripts/test-detections.sh` | 30 s |
| Site B tunnel | `./scripts/test-siteb.sh` | 2 min |
| Response | `./scripts/test-response.sh` | 3 min |
| Email headers | `docker run --rm -v "$PWD/email:/email:ro" ot-lab-device sh -c 'python -I /email/check_headers.py /email/samples/*.eml'` | 5 s |
| AI recording, then experiments | `./scripts/ai-collect.sh`, then see `docs/ai.md` | 45 min |

## Automated checks

`scripts/ci-checks.sh` runs 9 checks. GitHub runs it on every push (`.github/workflows/checks.yml`), and the result is the badge at the top of the README.

To run it locally, install ShellCheck, nftables, and `pip install numpy==2.1.3 scikit-learn==1.5.2 cfn-lint==1.20.0`, then run `./scripts/ci-checks.sh`.

## Response mode

| Mode | Command |
|---|---|
| Alert-only (default) | `docker compose up -d responder` |
| Active block, 10 minutes | `RESPONSE_MODE=block BLOCK_SECONDS=600 docker compose up -d responder` |
| Unblock by hand | `docker exec responder /responder/unblock.sh <ip> "<reason>"` |

## Change a firewall rule

1. Edit `firewall/rules.nft`.
2. Run `docker compose up -d --build firewall`. Traffic between zones stops for a few seconds, the blocklist is emptied, and the WireGuard tunnel reconnects.
3. Run `./scripts/test-firewall.sh` and `./scripts/healthcheck.sh`.
4. Commit the change.

## Add a new device

1. Add its address to `known_devices` in `zeek/lab-detect.zeek`.
2. Run `docker compose restart zeek-it zeek-ot`.
3. Start the device. Doing it in this order avoids a false unknown device alert (ticket 6).

## Roll back

```bash
git checkout -- firewall/rules.nft zeek/lab-detect.zeek
docker compose up -d --build firewall
docker compose restart zeek-it zeek-ot
./scripts/healthcheck.sh
```

## Logs

Zeek writes its logs to `logs/it` and `logs/ot` and starts a new file every hour. Old files are renamed with a timestamp, for example `conn.2026-12-22-18-00-00.log`.

| Task | Command |
|---|---|
| Compress rotated logs, delete ones older than 7 days | `./scripts/log-maintenance.sh` |
| Keep 30 days instead | `./scripts/log-maintenance.sh 30` |
| See log size | `du -sh logs/*` |

Run it weekly. The health check fails if the `logs` folder grows past 2 GB.

## Stop and reset

| Task | Command |
|---|---|
| Stop, keep logs | `docker compose down` |
| Start again | `docker compose up -d` |
| Full reset | `docker compose down`, then delete the `logs` folder and `wireguard/*.key`, `wireguard/*.pub`, then run `./scripts/setup.sh` |

## Troubleshooting

| Problem | Fix |
|---|---|
| `pull access denied for ot-lab-...` | Images not built yet. Run `./scripts/setup.sh` |
| `Lab networks already exist` | Another copy is running. Stop it with `docker compose down` in that folder |
| `WireGuard failed` in `docker logs firewall` | The Docker kernel has no WireGuard. Docker Desktop and recent Linux kernels include it |
| Health check fails right after start | Wait one minute and run `./scripts/healthcheck.sh` again |
| `permission denied` on the Docker socket | Add your user to the `docker` group, then sign out and in again |
