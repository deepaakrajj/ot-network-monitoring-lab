# AI detection: per-device Isolation Forest

Code: `ai/detector.py`. Image: `ot-lab-ai` (Python 3.12, scikit-learn 1.5.2).

## How it works

1. Zeek `conn.log` is grouped by source device into 1-minute windows.
2. Each window becomes 5 numbers: connections, bytes sent, bytes received, unique destinations, unique ports.
3. One Isolation Forest per device is trained on clean baseline windows only. A device needs 10 windows to get a model; before that its windows are labelled `NEW`.
4. A window is an `ANOMALY` when it scores lower than every training window, by a small margin.
5. In live mode, each finished minute is scored about 20 s after it ends. Anomalies are written as `AI::Anomaly` alerts, which the responder reads.

## Test traffic

Recorded for 45 minutes with `scripts/ai-collect.sh`. Timeline: `docs/evidence/ai/periods.csv`.

In this document, **exfil** (short for exfiltration) means data being quietly sent out of a network.

| Minutes | Phase |
|---|---|
| 0-15 | Baseline (training) |
| 15-20 | Normal (false alarm check) |
| 20-25 | Exfil 1: the HMI sends 4 KB of random bytes every 10 s to a temporary host (10.10.20.50) on the OT network |
| 25-28 | Gap |
| 28-38 | New legitimate device hmi-2 (10.10.20.22) starts polling the PLC |
| 38-43 | Exfil 2: same as exfil 1, while hmi-2 is still running |
| 43-45 | After |

No Zeek rule covers this traffic: the HMI is a known device, it uses only one destination and port, and it sends no Modbus writes.

## Results (2026-12-22)

| Model | Exfil 1 windows | Exfil 2 windows | False alarms | First alert after start |
|---|---|---|---|---|
| Without fix (`JITTER=0`) | 0 of 4 | 0 of 4 | 0 | none |
| Static, with fix | 4 of 4 | 4 of 4 | 0 | 68 s |
| Rolling retrain, naive | 1 of 4 | 0 of 4 | 0 | 68 s (exfil 1 only) |
| Rolling retrain, excluding flagged windows | 4 of 4 | 4 of 4 | 0 | 68 s |
| Zeek rules | no alert | no alert | 0 | - |

- **New device:** hmi-2 was `NEW` for 10 windows, then learned as normal after 11 minutes, with no anomaly alerts.
- **Poisoning:** naive retraining learned exfil 1 as normal and then missed exfil 2 completely. Excluding flagged windows from retraining kept both detected.
- **False alarms:** none on any other device in any phase.

Evidence: `docs/evidence/ai/report-jitter0.txt`, `docs/evidence/ai/report-jitter0.05.txt`, and the JSON reports.

## Problem found: identical windows

The HMI's normal minutes were almost identical. With no variation, Isolation Forest cannot split the data, so every window, including exfil, got the same score and nothing was flagged. Fix: train on the real windows plus 5 copies with small random noise (`JITTER=0.05` on log-scaled values). See ticket 7.

## Live test with automated response

`scripts/test-ai-live.sh`, 2026-12-22 13:07 MST, responder in block mode for 300 s. For 4 minutes, the HMI sent test traffic to 10.10.20.50 and the IT workstation sent test traffic to 10.10.40.66.

| Device | First AI alert | Responder | Effect |
|---|---|---|---|
| IT workstation 10.10.40.10 | 49 s after start | `BLOCKED`, 0.014 s after the alert | Lost historian access until unblocked |
| HMI 10.10.20.20 (allowlisted) | 49 s after start | `SKIPPED_ALLOWLIST` | Kept polling the PLC |

No other device was flagged. Evidence: `docs/evidence/ai/live-test.txt`

## Rule-based vs AI

| | Zeek rules | Isolation Forest |
|---|---|---|
| Port scan, Modbus write, unknown device | Caught in under 2 s | Not tested against these |
| Slow transfer from a known device | Missed | Caught in every exfil window |
| Explains why | Yes, named rule | Only a score and the window's numbers |
| Speed | Per connection | Per minute, 49-68 s |

## Limits

- Detection takes up to about a minute because it scores whole minutes.
- A device that goes silent produces no window, so a stopped device is not flagged.
- Blocking the workstation at the firewall cut its historian access, but not its transfer to 10.10.40.66, because both are on the IT network and that traffic never crosses the firewall.
- The allowlisted HMI can never be blocked automatically, even when it misbehaves. That is intended for safety, but it means an operator has to act.
- The models are small and trained on 15 minutes. Real sites need days of baseline covering shift changes and maintenance.
- Excluding flagged windows can also hide a real change that happens to be flagged. New behaviour still needs a person to approve it.
- Log times inside the containers are UTC.
