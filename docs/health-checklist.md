# Health checklist

Run `./scripts/healthcheck.sh` (27 checks). If a line says FAIL, start here:

| Check | If it fails, look at |
|---|---|
| Container running | `docker compose ps -a`, then `docker logs <name>` |
| No published ports | Remove any `ports:` section from `docker-compose.yml` |
| Firewall policy is DROP | `docker logs firewall` should say "Firewall rules loaded" |
| Workstation to historian | `docker logs historian`, then the firewall counters |
| Historian to PLC | `docker logs plc`, then the firewall counters |
| HMI to PLC | `docker logs hmi`. Same network, so the firewall is not involved |
| Workstation cannot reach PLC | Order of rules in `firewall/rules.nft` |
| No internet access | `inhibit_ipv4` is set on all three networks |
| Current plant data | `docker logs --tail 5 it-workstation` |
| Zeek logs updating | `docker logs zeek-it` or `docker logs zeek-ot` |

Firewall counters: `docker exec firewall nft list chain inet lab forward`

Also check by hand once a week:
- Free disk space: `df -h .`
- Log size: `du -sh logs`

## Added checks

| Check | If it fails, look at |
|---|---|
| Disk under 90% full | `du -sh logs/*`. Archive or delete old Zeek logs |
| Zeek capture loss under 5% | `docker exec zeek-ot cat capture_loss.log`. Check `Pcap::snaplen` and CPU load. See ticket 4 |
| WireGuard handshake in the last 3 minutes | `docker exec firewall wg show`. Restart `siteb-router` |

## Weekly

1. Run `./scripts/healthcheck.sh` and save the output in `docs/evidence/`.
2. Read `logs/response/actions.log` for blocks and allowlist skips.
3. Read both `notice.log` files for alerts no one has looked at.
4. Run `./scripts/repo-audit.sh` before sharing the repo.
