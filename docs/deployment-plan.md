# Deployment plan

Each target was set before the task started, and the times were recorded with `scripts/plan.sh`. The first build steps (networks, PLC and HMI, first Zeek sensor, baseline, first firewall) were done before timing began, so they are not listed.

| Task | Target | Started | Finished | Result |
|---|---|---|---|---|
| A. Move firewall to nftables, add test host | 30 min | 2026-12-22 01:40 | 2026-12-22 01:52 | Met (12 min) |
| B. Sensor tuning and diagrams | 45 min | 2026-12-22 01:52 | 2026-12-22 02:04 | Met (12 min) |
| C. Detections and false positive tuning | 60 min | 2026-12-22 02:12 | 2026-12-22 02:24 | Met (12 min) |
| D. Site B WAN tunnel and routes | 60 min | 2026-12-22 02:28 | 2026-12-22 02:38 | Met (10 min) |
| E. Response module and tests | 60 min | 2026-12-22 02:46 | 2026-12-22 02:53 | Met (7 min) |
| F. Email header checker | 30 min | 2026-12-22 02:54 | 2026-12-22 02:56 | Met (2 min) |
| G. AWS VPC, Flow Logs, detection | 60 min | 2026-12-22 02:59 | 2026-12-22 03:41 | Met (42 min) |
| H. AI detection | 120 min | 2026-12-22 03:57 | 2026-12-22 13:22 | Missed (565 min): 45-minute recording, overnight pause, and the identical-window fix |
| I. Customer folder and health report | 45 min | 2026-12-22 13:31 | 2026-12-22 13:35 | Met (4 min) |
| J. Setup script and guide for clean install | 30 min | 2026-12-22 13:42 | 2026-12-22 13:42 | Not measured: the timer was started and stopped in the same step |
