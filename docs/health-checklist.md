# Health checklist

Run `./scripts/healthcheck.sh`. It runs 27 checks and ends with `RESULT: healthy` or `RESULT: needs attention`. If a line says FAIL, use the table below.

## What each check means

| Check | What it proves | If it fails, look at |
|---|---|---|
| Container running (11 checks) | Every lab container is up | `docker compose ps -a`, then `docker logs <name>` |
| No published ports | Nothing in the lab is reachable from outside the computer | Remove any `ports:` section from `docker-compose.yml` |
| Firewall default policy is DROP | The firewall blocks everything not explicitly allowed | `docker logs firewall` should say "Firewall rules loaded" |
| IT workstation reaches historian | The approved office path works | `docker logs historian`, then the firewall counters |
| Historian reaches PLC | The historian can still read plant data | `docker logs plc`, then the firewall counters |
| HMI reaches PLC | Operators can see the process. Same network, so the firewall is not involved | `docker logs hmi` |
| IT workstation cannot reach PLC | Segmentation is working | Order of rules in `firewall/rules.nft` |
| Historian cannot reach the internet | The lab is isolated | `inhibit_ipv4` is set on every network in `docker-compose.yml` |
| WireGuard handshake in the last 3 minutes | The tunnel to Site B is up | `docker exec firewall wg show`, then restart `siteb-router` |
| HMI-B reaches Site B PLC | Traffic flows through the tunnel | `docker logs hmi-siteb`, `docker logs siteb-router` |
| Site B PLC cannot reach main site PLC | Site B cannot reach into the main site | `siteb/rules.nft` and `firewall/rules.nft` |
| Workstation receives current plant data | Data reaches the office end to end | `docker logs --tail 5 it-workstation` |
| Zeek IT and OT logs updated in the last minute | Both sensors are recording | `docker logs zeek-it` or `docker logs zeek-ot` |
| Disk under 90% full, logs under 2 GB | Logs will not fill the disk | Run `./scripts/log-maintenance.sh`, then `du -sh logs/*` |
| Zeek IT and OT capture loss under 5% | The sensors are not missing traffic | `docker exec zeek-ot cat capture_loss.log`. Check `Pcap::snaplen` and CPU load. See ticket 4 |

Firewall counters: `docker exec firewall nft list chain inet lab forward`

## Weekly

1. Run `./scripts/healthcheck.sh` and save the output in `docs/evidence/`.
2. Run `./scripts/log-maintenance.sh` to compress rotated logs and delete ones older than 7 days.
3. Read `logs/response/actions.log` for blocks and allowlist skips.
4. Read both `notice.log` files for alerts no one has looked at yet.
5. Run `./scripts/repo-audit.sh` before sharing the repository.
