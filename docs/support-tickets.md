# Support tickets

Real problems from building this lab, written in ticket format. Times are MST.

## Ticket 1: Lab containers can reach the internet
- **Date:** 2026-12-21
- **Priority and time to resolve:** Not recorded. Timing started after this ticket.
- **Impact:** The lab was not isolated, which broke a project safety rule.
- **Symptom:** The firewall container pinged 1.1.1.1 with 0% loss, although masquerade was off.
- **Cause:** The Docker bridges still had gateway addresses, so containers had a way out through the host.
- **Fix:** Set `inhibit_ipv4` on all three bridges.
- **Check:** Three internet tests showed 100% loss. IT to OT routing showed 0% loss.
- **Prevention:** `scripts/healthcheck.sh` tests internet access.

## Ticket 2: IT to OT routing fails after setting networks to internal
- **Date:** 2026-12-21
- **Priority and time to resolve:** Not recorded. Timing started after this ticket.
- **Impact:** The firewall could not route between zones.
- **Symptom:** Ping from IT to OT went from 0% to 100% loss after adding `internal: true`.
- **Investigation:** Created a test internal network and read its rules with `iptables-save`.
- **Cause:** Docker adds rules that drop traffic with a source or destination outside the bridge subnet. With `bridge-nf-call-iptables=1`, they also apply to bridged traffic.
- **Fix:** Removed `internal: true` and used the fix from ticket 1.
- **Check:** IT to OT ping returned to 0% loss, and internet stayed blocked.

## Ticket 3: "pull access denied" when starting a test container
- **Date:** 2026-12-21
- **Priority and time to resolve:** Not recorded. Timing started after this ticket.
- **Impact:** The routing test could not start.
- **Symptom:** `pull access denied for ot-lab-firewall, repository does not exist`.
- **Cause:** The image is built locally and had not been built yet, so Docker looked for it on Docker Hub.
- **Fix:** Created the Dockerfile and ran `docker compose up -d --build`.
- **Check:** The image built and the firewall container started.
- **Prevention:** The deployment guide builds images first.

## Ticket 4: Zeek missing most traffic under load
- **Date:** 2026-12-22
- **Priority:** High. A sensor that misses 90% of traffic cannot be trusted for detection.
- **Impact:** Zeek could not follow large transfers on the IT network.
- **Symptom:** `capture_loss.log` showed 90.6% loss and Zeek raised `CaptureLoss::Too_Much_Loss`, but the kernel reported 0 dropped packets.
- **Cause:** Virtual interfaces merge packets into ones larger than Zeek's default capture size, so packets were cut short.
- **Fix:** Added `Pcap::snaplen=65535` to both sensors.
- **Check:** Same test showed 0.0% loss and no notice.
- **Time to resolve:** About 6 minutes, from the first loss report (01:56:45) to the verified fix (02:02:13).
- **Prevention:** `capture_loss.log` is now written every minute.

## Ticket 5: Sensor load test raised an unknown device alert
- **Date:** 2026-12-22
- **Priority:** Medium. No outage, but false alerts waste analyst time and hide real ones.
- **Impact:** A planned maintenance test looked like a new device on the IT network.
- **Symptom:** `Lab::Unknown_Device` for 10.10.40.201 during `scripts/sensor-load-test.sh`.
- **Cause:** The test containers use addresses that were not in the known device list.
- **Fix:** Reserved 10.10.40.200-207 for maintenance tests and skipped only the unknown device check there.
- **Check:** Load test raised no alert. The detection test still raised all 3 alerts.
- **Time to resolve:** About 5 minutes, from the alert (02:17:42) to the verified fix (02:22).

## Ticket 6: New Site B HMI raised an unknown device alert
- **Date:** 2026-12-22
- **Priority:** Low. The alert was correct, but it came from a planned change.
- **Impact:** A planned device looked like an intruder on the OT network.
- **Symptom:** `Lab::Unknown_Device` for 10.10.20.21 at 02:29:36.
- **Cause:** The device list was edited, but Zeek was not restarted before the new device started. Zeek only reads the list at startup.
- **Fix:** Restarted both Zeek sensors.
- **Check:** HMI-B traffic continued with no new unknown device alert. Health check passed.
- **Time to resolve:** About 5 minutes, from the alert (02:29:36) to the restart (02:34:51).
- **Prevention:** Change order is now: update the device list, restart Zeek, then start the device.

## Ticket 7: AI model missed every test transfer
- **Date:** 2026-12-22
- **Priority:** High. A detector that flags nothing gives false confidence.
- **Impact:** The Isolation Forest labelled all exfil windows as normal.
- **Symptom:** With `JITTER=0`, 0 of 8 exfil windows flagged. Every HMI window had the same score.
- **Cause:** The HMI's normal minutes were identical, so the trees had nothing to split on and every input scored the same.
- **Fix:** Train on the real windows plus 5 copies with small random noise.
- **Check:** Same data with the fix: 8 of 8 exfil windows flagged, 0 false alarms.
- **Time to resolve:** Not recorded. Found while testing the detector before the 45-minute recording.

## Ticket 8: Docker stopped responding after the clean install test
- **Date:** 2026-12-22
- **Priority:** High. No lab commands could run.
- **Impact:** Health check hung. `docker ps` did not answer within 15 seconds.
- **Symptom:** `DOCKER NOT RESPONDING` at 16:51, shortly after the test WSL distribution was removed.
- **Likely cause:** The removed distribution was still switched on in Docker Desktop's WSL integration. Not confirmed.
- **Fix:** Restarted Docker Desktop. It also updated itself (engine 29.10.1 to 29.10.2). Started the lab with `docker compose up -d`.
- **Check:** All 27 health checks passed. Repo audit found 0 problems.
- **Time to resolve:** About 7 minutes (16:51 to 16:58).
- **Prevention:** Turn off WSL integration for a distribution in Docker Desktop before removing it.
