# Evidence index

Raw output from the lab, saved as text files and screenshots. Times are MST unless a file says UTC. Screenshot numbers follow the order the work was done, not the README sections.

## Network and firewall

| What | Text | Screenshot |
|---|---|---|
| Networks with Purdue labels | | `01-networks-purdue.png` |
| Internet leak, and `internal: true` breaking routing | `01-leak-and-routing.txt` | |
| Docker rule that caused the routing failure | | `01-root-cause-iptables.png` |
| Isolation fixed | | `01-isolation-fixed.png` |
| IT to DMZ to OT data path | | `03-it-dmz-ot-path.png` |
| Firewall before and after (iptables version) | `08-firewall-before.txt`, `08-firewall-after.txt`, `08-firewall-counters.txt`, `08-zeek-it-to-plc.txt` | `08-firewall-before-after.png` |
| Firewall moved to nftables | `11-nftables-paths.txt`, `11-nftables-rules.txt` | `11-nftables.png` |

## Sensor and detections

| What | Text | Screenshot |
|---|---|---|
| First Modbus traffic between HMI and PLC | | `02-modbus-traffic.png` |
| First Zeek logs on OT | | `04-zeek-ot-logs.png` |
| 5-minute baseline | `05-baseline.txt` | `05-baseline.png` |
| Capture loss before and after tuning | `02-capture-loss-before.txt`, `02-capture-loss-after.txt` | `02-capture-loss-before.png`, `02-capture-loss-after.png` |
| Load tests used while tuning the false alarm | `02-capture-loss-fp-check.txt`, `02-capture-loss-fp-after.txt` | |
| Detection test | `03-detections.txt` | `03-detections.png` |
| False alarm before and after tuning | `03-false-positive-before.txt`, `03-false-positive-after.txt` | `03-false-positive.png`, `03-tuned.png` |

## Site B, response, email, AWS

| What | Text | Screenshot |
|---|---|---|
| Unknown device alert for the planned Site B HMI (ticket 6) | `04b-unknown-hmi-b.txt` | |
| Site B tunnel, routes, WAN view, Zeek view | `04b-siteb.txt` | `04b-siteb.png` |
| Response tests | `05-response.txt` | `05-response.png` |
| Email header checks | `06-email.txt` | `06-email.png` |
| AWS stack resources | | `07-aws-stack.png` |
| AWS Flow Logs detection, run 1 | | `07-aws-flowlogs-run1.png` |
| AWS Flow Logs detection, run 2 | `07-aws-flowlogs.txt` | `07-aws-flowlogs.png` |
| AWS deploy and delete times | `07-aws-times.txt` | |

## AI detection (`ai/` folder)

| What | Files | Screenshot |
|---|---|---|
| 45-minute recording: timeline, connection logs, rule alerts | `periods.csv`, `it-conn.log`, `ot-conn.log`, `it-notice.log`, `ot-notice.log` | |
| Experiment without the fix | `report-jitter0.txt`, `report-jitter0.json` | `08-ai-jitter0.png` |
| Experiment with the fix | `report-jitter0.05.txt`, `report-jitter0.05.json` | `08-ai-fixed.png` |
| Live AI test with automated response | `live-test.txt` | `08-ai-live.png` |

## Health checks and clean install

| What | Text | Screenshot |
|---|---|---|
| Health check, 17 checks (first version) | `10-healthcheck.txt` | `10-healthcheck.png` |
| Health check after sensor tuning | `02-healthcheck-after-tuning.txt` | |
| Health check, 27 checks | `09-healthcheck.txt` | `09-healthcheck.png` |
| Clean install on a fresh Ubuntu | see `docs/clean-install-test.md` | `10-clean-install.png` |
| Investigation helper on the IT workstation | | `12-investigate.png` |
| Investigation helper on the IT workstation | | `12-investigate.png` |
