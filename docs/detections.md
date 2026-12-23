# Detections

Zeek script: `zeek/lab-detect.zeek`. Alerts go to `notice.log` on each sensor.

| Detection | Logic | Sensor |
|---|---|---|
| Port scan | One source tries 15 different address and port pairs within 1 minute | IT and OT |
| Unauthorized Modbus write | Write function code (5, 6, 15, 16, 22, 23) from a host not in `modbus_writers` | OT |
| Unknown device | Source inside 10.10.0.0/16 that is not in `known_devices` | IT and OT |

## Test traffic

All inside the lab, run by `scripts/test-detections.sh`:
- Port scan of 50 ports from the test host (`attacker`, 10.10.40.66) toward the PLC. The firewall dropped it.
- A temporary device (10.10.20.99) joined the OT network and wrote 50 to the PLC setpoint register. That value was already set, so the process did not change.

## Results, first run (2026-12-22, times in MST)

| Test | Traffic started | Alert time | Delay |
|---|---|---|---|
| Port scan | 02:15:06 | 02:15:08 | 2 s |
| Unknown device | 02:15:12 | 02:15:12 | under 1 s |
| Modbus write, function 6 | 02:15:12 | 02:15:12 | under 1 s |

A second run after tuning raised the same 3 alerts. Evidence: `docs/evidence/03-detections.txt`

## False positive and tuning

| | Before tuning | After tuning |
|---|---|---|
| Sensor load test from 10.10.40.201 | `Lab::Unknown_Device` | no alert |
| Detection test | 3 alerts | 3 alerts |

Fix: 10.10.40.200-207 is reserved for maintenance tests and skipped by the unknown device check only. Port scan and Modbus write checks still cover it.

Trade-off: a device using that range would not raise an unknown device alert. The range is kept small and documented for that reason.

Evidence: `docs/evidence/03-false-positive-before.txt`, `docs/evidence/03-false-positive-after.txt`

## Limits

- Fixed thresholds and lists. Device lists must be updated when the network changes.
- The firewall cannot stop a device that only talks inside the OT network. Zeek can detect it, but blocking needs switch controls such as port security or 802.1X.
- Address-based lists can be fooled by a device copying a known address.
