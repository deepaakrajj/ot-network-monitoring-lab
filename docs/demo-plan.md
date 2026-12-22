# 3-minute demo plan

Record with Windows Snipping Tool (Win + Shift + R) or OBS Studio. Terminal font size 16 or larger. Lab running and healthy before you start. Keep the AWS console and any account details off screen.

| Time | Show | Say (short version) | Command |
|---|---|---|---|
| 0:00-0:20 | README plain-language overview | "A small plant network in Docker: office, buffer zone, and plant, built on the Purdue model, with monitoring and automated response." | Browser: GitHub README |
| 0:20-0:40 | Network diagram | "Office PCs can't reach the controller. They read plant data from a historian in the buffer zone." | README Network section |
| 0:40-1:00 | Health check | "27 checks: containers, firewall rules, tunnel, sensors, disk, capture loss." | `./scripts/healthcheck.sh` |
| 1:00-1:30 | Firewall + detections | "Office to PLC is blocked. A scan, an unknown device, and a Modbus write are each detected in under 2 seconds." | `./scripts/test-firewall.sh` then `./scripts/test-detections.sh` |
| 1:30-2:00 | Sensor tuning | "Zeek was missing 90% of heavy traffic. Raising its capture size brought it to 0%." | Screenshots `02-capture-loss-before` and `-after` |
| 2:00-2:30 | AI + response | "Isolation Forest caught a slow transfer no rule covered. The responder blocked the office PC in 14 milliseconds and never blocks the PLC or operator screens." | `docs/ai.md` results table, screenshot `08-ai-live` |
| 2:30-2:50 | Site B, email, AWS | "Encrypted link to a second site, an email header checker, and VPC Flow Logs with a detection on AWS." | README sections |
| 2:50-3:00 | Customer folder | "Deployment plan with real times, 7 support tickets, and a clean install that worked first time." | `docs/customer/README.md` |

## Rules for the recording

- Show only real output from the lab. Do not edit numbers in the video.
- Say "lab" and "test traffic". No real attacks or real plants were involved.
- If a live command takes too long, cut the wait in editing and say so on screen.
