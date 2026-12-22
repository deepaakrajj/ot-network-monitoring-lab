# Support tickets

Real problems from building this lab, written in ticket format.

## Ticket 1: Lab containers can reach the internet
- **Date:** 2026-12-21
- **Impact:** The lab was not isolated, which broke a project safety rule.
- **Symptom:** The firewall container pinged 1.1.1.1 with 0% loss, although masquerade was off.
- **Cause:** The Docker bridges still had gateway addresses, so containers had a way out through the host.
- **Fix:** Set `inhibit_ipv4` on all three bridges.
- **Check:** Three internet tests showed 100% loss. IT to OT routing showed 0% loss.
- **Prevention:** `scripts/healthcheck.sh` tests internet access.

## Ticket 2: IT to OT routing fails after setting networks to internal
- **Date:** 2026-12-21
- **Impact:** The firewall could not route between zones.
- **Symptom:** Ping from IT to OT went from 0% to 100% loss after adding `internal: true`.
- **Investigation:** Created a test internal network and read its rules with `iptables-save`.
- **Cause:** Docker adds rules that drop traffic with a source or destination outside the bridge subnet. With `bridge-nf-call-iptables=1`, they also apply to bridged traffic.
- **Fix:** Removed `internal: true` and used the fix from ticket 1.
- **Check:** IT to OT ping returned to 0% loss, and internet stayed blocked.

## Ticket 3: "pull access denied" when starting a test container
- **Date:** 2026-12-21
- **Impact:** The routing test could not start.
- **Symptom:** `pull access denied for ot-lab-firewall, repository does not exist`.
- **Cause:** The image is built locally and had not been built yet, so Docker looked for it on Docker Hub.
- **Fix:** Created the Dockerfile and ran `docker compose up -d --build`.
- **Check:** The image built and the firewall container started.
- **Prevention:** The deployment guide builds images first.
