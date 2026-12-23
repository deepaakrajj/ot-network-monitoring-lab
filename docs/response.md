# Automated response

`responder` reads alerts from both Zeek sensors and the AI detector, and acts on the source IP address. It shares the firewall's network stack, so it updates the firewall blocklist directly. Restarting it never touches the firewall rules.

## Modes

| Mode | What it does | Start it with |
|---|---|---|
| Alert-only (default) | Logs what it would block. Changes nothing | `docker compose up -d responder` |
| Active block | Adds the source IP to the blocklist with a timeout | `RESPONSE_MODE=block docker compose up -d responder` |

Block time: `BLOCK_SECONDS`, default 600.

## Safety

- PLC, HMI, HMI-B, and Site B PLC are in `responder/allowlist.txt`. The responder never blocks them.
- The firewall also ignores the blocklist for those addresses, so a mistake in one layer is caught by the other.
- Alert-only is the default because a wrong block in OT can cut operators off from the process.

## Commands

| Task | Command |
|---|---|
| Show blocked IPs | `docker exec firewall nft list set inet lab blocklist` |
| Unblock by hand | `docker exec responder /responder/unblock.sh <ip> "<reason>"` |
| Read the action log | `column -t -s $'\t' logs/response/actions.log` |

Action log columns: time (UTC), mode, action, IP, reason, block seconds, alert time, seconds from alert to action.

## Test results (2026-12-22, `scripts/test-response.sh`)

| Test | Result |
|---|---|
| Alert-only: port scan from 10.10.40.66 | `ALERT_ONLY` 0.385 s after the alert. Not blocked. Still reached the historian |
| Active block, 30 s | `BLOCKED` 0.448 s after the alert, 2.51 s after the scan started |
| During the block | Scanning host blocked from the historian. IT workstation, HMI, HMI-B, and historian kept working |
| Expiry | Blocklist empty after 30 s. Access returned |
| Allowlisted HMI sends a Modbus write | Alert raised, `SKIPPED_ALLOWLIST`. Never blocked |
| Manual unblock | `UNBLOCKED` with a reason. Access returned |

Evidence: `docs/evidence/05-response.txt`

## Limits

- Blocks only traffic that crosses the firewall. A device talking only inside the OT network cannot be blocked here.
- If an attacker copies a real device's address, blocking that address also blocks the real device.
- Reloading the firewall rules empties the blocklist.
- Expiry is done by nftables and is not written to the action log.
- Log times are UTC. Phoenix time is UTC minus 7 hours.
