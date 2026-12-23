# Incident response runbook

What to do when the lab raises an alert. Written for a plant network, where keeping the process running safely comes first.

## Rules for OT

1. **Safety and the process come first.** Never block, restart, or change a PLC or operator screen without the plant operator agreeing.
2. **Look before you act.** Most alerts are planned work. Check before you contain anything.
3. **Contain at the boundary.** Block office or unknown hosts at the firewall. Do not touch plant equipment.
4. **Write it down.** Every alert that needed action gets a support ticket.

## Severity

| Severity | Meaning | Respond within |
|---|---|---|
| High | Could change the process: writes to a PLC, unknown device talking to a PLC | 15 minutes |
| Medium | Reconnaissance or unusual traffic, nothing changed yet | 1 hour |
| Low | Sensor or system health, no sign of an attacker | Same working day |

## First step for every alert

```bash
./scripts/investigate.sh <source ip>
```

It shows, for that address: whether it is a known or allowlisted device, its alerts, its connections, any Modbus commands, responder actions, and whether it is blocked right now.

## Playbooks

### Unauthorized Modbus write (`Lab::Unauthorized_Modbus_Write`), High

**Means:** a host not approved to write sent a command that can change a PLC setting.

1. Run `investigate.sh` on the source. Note the function code and how many writes were sent.
2. Call the plant operator. Ask: is anyone doing planned work? Did any setpoint or tank level change?
3. Check the PLC values: `docker logs --tail 5 hmi`.
4. **Planned work:** add the host to `modbus_writers` in `zeek/lab-detect.zeek`, restart Zeek, and record why.
5. **Not planned, source in IT:** block it: `docker exec firewall nft add element inet lab blocklist "{ <ip> timeout 1h }"`.
6. **Not planned, source in OT:** the firewall cannot stop traffic inside OT. Find the device physically, unplug it with the operator's agreement, and restore any changed setpoint from the HMI.
7. Open a ticket.

### Unknown device (`Lab::Unknown_Device`), High if it talks to a PLC, otherwise Medium

**Means:** a source address that is not in the device list.

1. Run `investigate.sh`. Did it talk to a PLC? Did it send Modbus writes?
2. Check with the operator and IT for planned work: a contractor laptop, a new device, or a maintenance test.
3. **Planned:** add it to `known_devices`, restart Zeek, then let it run (ticket 6 explains this order).
4. **Not planned:** treat it as a rogue device. Locate and unplug it with the operator's agreement. If it is in IT, block it at the firewall.
5. Open a ticket.

### Port scan (`Lab::Port_Scan`), Medium

**Means:** one host tried 15 or more address and port pairs within a minute.

1. Run `investigate.sh`. Which zone is the source in? What did it scan?
2. Check for an approved vulnerability scan or IT tool.
3. **Approved:** record it. If it happens regularly, consider tuning.
4. **Not approved, source in IT:** block it for 1 hour, then check that PC for malware with the IT team.
5. Open a ticket if it was not approved.

### AI anomaly (`AI::Anomaly`), Medium

**Means:** a device's traffic in the last minute did not look like its normal pattern. The model does not say why.

1. Run `investigate.sh`. Compare its connections with the baseline in `docs/evidence/05-baseline.txt`. Look for new destinations, new ports, or much more data sent.
2. Check with the operator for changes: new software, a firmware update, a schedule change.
3. **Explained change:** record it. The rolling model will learn it, but only if a person confirms it is normal.
4. **Not explained:** treat it as possible data theft. If the device is in IT, block it. If it is an allowlisted plant device, it cannot be blocked automatically. Escalate to the operator and isolate it by hand only with agreement.
5. Open a ticket.

### Sensor missing traffic (`CaptureLoss::Too_Much_Loss`), Low

**Means:** Zeek is missing traffic, so other alerts may not fire.

1. Read the latest report: `docker exec zeek-ot sh -c "zeek-cut percent_lost < capture_loss.log | tail -n 3"`.
2. Check that `Pcap::snaplen=65535` is still in both Zeek commands in `docker-compose.yml`.
3. Check CPU load with `docker stats --no-stream`.
4. See ticket 4 for the earlier cause and fix.

### Health check failure, Low unless the firewall or sensors are down

1. Run `./scripts/healthcheck.sh` and read which line failed.
2. Use the matching row in `docs/health-checklist.md`.
3. If the firewall policy is not DROP, or the IT workstation can reach the PLC, treat it as **High**: segmentation is broken.

## Undo a block

```bash
docker exec responder /responder/unblock.sh <ip> "<reason>"
```

## After every incident

- Open a ticket in `docs/support-tickets.md`: date, priority, impact, cause, fix, time to resolve.
- If the alert was a false alarm, tune the rule or the device list, then rerun `./scripts/test-detections.sh` to check nothing else broke.
