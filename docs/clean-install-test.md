# Clean install test

Goal: a new person can deploy the lab using only the README and `docs/deployment-guide.md`.

## Setup

| Item | Value |
|---|---|
| Date | 2026-12-22 |
| Machine | Windows 11, Docker Desktop with Docker engine 29.10.1 |
| Environment | New WSL distribution `Ubuntu-22.04`, new user `test`, nothing installed except what Ubuntu includes |
| Before the test | Main lab stopped, lab images deleted (`ot-lab-*`, `zeek/zeek:8.0`) |
| Commands used | Only the three in the README: `git clone`, `cd`, `./scripts/setup.sh` |

## Attempts

| Attempt | Start (clone) | End (health check) | Time | Failures | Result |
|---|---|---|---|---|---|
| 1 | 16:08:10 | 16:09:49 | 1 min 39 s | None | 27 of 27 checks passed |

## Extra checks in the clean copy

| Test | Result |
|---|---|
| `./scripts/test-firewall.sh` | IT to PLC blocked. Other 3 paths open |
| `./scripts/test-detections.sh` | Port scan, unknown device, and Modbus write all detected |

Screenshot: `docs/screenshots/10-clean-install.png`

## Limits of this test

- Docker Desktop shares its build cache between WSL distributions. Deleting the images did not delete that cache, so most downloads were skipped. On a machine that has never built these images, expect several more minutes.
- Same computer and same Docker engine as the main lab. A different computer was not tested.
- Only Docker Desktop on Windows was tested, not Docker Engine on native Linux.

## Before this test

Before `scripts/setup.sh` existed, deploying needed manual steps for log folders, WireGuard keys, and the AI image that were spread across several documents. The setup script and the rewritten deployment guide were written to remove those steps before this test was run.
