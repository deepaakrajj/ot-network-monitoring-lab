# Threat model

What an attacker could try against this plant network, what in the lab stops or detects it, and what risk is left. Evidence comes from this lab's own tests.

## What we protect

| Asset | Why it matters |
|---|---|
| PLC and Site B PLC | They control the pumps. A wrong command changes the physical process |
| Operator screens (HMI) | Operators need them to see and control the process. Losing them is a safety problem |
| Historian data | Plant readings that the office relies on |
| The monitoring itself | If the sensors or responder fail, attacks go unseen |

## Trust boundaries

| Boundary | Enforced by |
|---|---|
| Office (IT) to buffer zone (DMZ) | Firewall: only port 8080 to the historian |
| Buffer zone to plant (OT) | Firewall: only the historian, only Modbus port 502, only to the PLC |
| Main site to Site B | WireGuard tunnel, plus default deny on both ends |
| Lab to internet | No route out and no published ports |

## Threats

| # | Threat | Entry point | Prevented by | Detected by | Evidence | Risk left |
|---|---|---|---|---|---|---|
| 1 | Phished office PC reaches the PLC directly | IT network | Firewall blocks IT to OT | Zeek IT sensor records the attempt (`S0`) | Firewall before and after test | Low |
| 2 | Attacker maps the plant network | IT network | Firewall drops the scan | `Lab::Port_Scan` in 2 s | `03-detections.txt` | Low |
| 3 | Rogue device plugged into the plant network | OT network | Not prevented: the firewall cannot see traffic inside OT | `Lab::Unknown_Device` in under 1 s | `03-detections.txt` | **Medium**: needs switch controls to block |
| 4 | Rogue device changes a PLC setting | OT network | Not prevented: Modbus has no login | `Lab::Unauthorized_Modbus_Write` in under 1 s | `03-detections.txt` | **Medium** |
| 5 | Compromised operator screen sends harmful writes | Allowlisted HMI | Not prevented: approved writers are trusted, and the HMI is never blocked automatically | Only if its traffic pattern changes (AI) | AI live test | **High**: needs operator procedures and endpoint protection |
| 6 | Plant data quietly sent out | Known device | Firewall blocks OT to IT and internet | AI anomaly in 49-68 s, no rule needed | `docs/ai.md` | Medium: an allowlisted device is detected but not blocked |
| 7 | Attacker reads or changes traffic between sites | WAN link | WireGuard encryption | Health check: tunnel handshake | WAN capture showed only UDP 51820 | Low |
| 8 | Attacker reaches the lab from the internet | Internet | No route in or out, no published ports | Health check: no ports, no internet | `01-leak-and-routing.txt`, ticket 1 | Low |
| 9 | Spoofed email tricks an operator | Email | Checker recommends quarantine | DMARC fail and Reply-To mismatch | `06-email.txt` | Medium: a lookalike domain that passes DMARC would get through |
| 10 | Attacker hides by making the sensor miss traffic | Heavy traffic | Capture size tuned | Capture loss check every minute, alert above 5% | Ticket 4 | Low |
| 11 | Attacker poisons the AI by blending in slowly | Known device | Retraining skips flagged windows | Poisoning test | `docs/ai.md` | Medium: very slow changes that never get flagged would still be learned |
| 12 | Attacker copies a known device's address | OT network | Not prevented | Not detected by address rules | `docs/attack-mapping.md` gaps | **Medium** |
| 13 | Wrong automatic block stops the plant | Responder | Alert-only by default, allowlist in two layers, blocks expire | Action log | `05-response.txt` | Low |

## What would reduce the remaining risk

| Risk | Next step |
|---|---|
| Rogue devices and copied addresses inside OT (3, 4, 12) | Managed switches with port security or 802.1X, so unknown devices cannot join |
| Compromised operator screen (5) | Endpoint allowlisting on the HMI, plus a written procedure for manual isolation |
| Lookalike email domains (9) | Domain age and lookalike checks at the mail gateway |
| Slow AI poisoning (11) | Require a person to approve any new normal behaviour before retraining uses it |
