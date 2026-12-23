# Security design proposal

**Customer:** Riverbend Water Treatment Plant (fictional), one main plant and one remote pump station
**Prepared by:** Deepak Raj Vinoj Rajishree
**Date:** 22 December 2026

## 1. Summary

Right now, the office computers can reach the machines that control the pumps. Those control machines do not ask for a password, and nobody is watching the network for strange activity. If one office computer is tricked by a fake email, an attacker could reach the plant equipment.

We compared two ways to fix this. We recommend the lower-cost one first: put a gatekeeper between the office and the plant, add a "camera" that watches network traffic, and let staff decide before anything is blocked. The equipment costs about $790 at published prices, plus staff time to set it up and check alerts each week.

## Words used in this proposal

| Word | Plain meaning |
|---|---|
| PLC | The small computer that runs the pumps and valves |
| Operator screen (HMI) | The screen control room staff use to watch and adjust the plant |
| IT / OT | IT is the office network. OT is the plant network |
| DMZ | A buffer zone between office and plant. Office staff get plant data here instead of touching the plant |
| Historian | A server in the buffer zone that keeps copies of plant readings |
| Firewall (nftables, OPNsense) | The gatekeeper that decides which network may talk to which |
| Zeek | Free software that watches network traffic and raises alerts, like a security camera |
| Network tap | A small device that gives the camera a copy of traffic without changing it |
| Modbus | The language the operator screen uses to talk to the PLC. It has no password |
| Setpoint | A target value on the PLC, such as the tank level to keep |
| WireGuard | An encrypted link between the main plant and the pump station |
| DMARC | An email check that shows whether a message really came from the sender it claims |
| Allowlisted | On a list of devices that are never blocked automatically |
| Alert-only | The system warns staff but does not block anything by itself |

## 2. Current state and risks

| Risk | Why it matters | Shown in the lab |
|---|---|---|
| Office and plant share one flat network | A phished office PC can reach the PLC directly | Before segmentation, IT workstation to PLC was open |
| Modbus has no login or encryption | Anyone who reaches the PLC can change setpoints | A test device wrote to the PLC with no credentials |
| No network monitoring | Scans, new devices, and setting changes go unnoticed | With Zeek: scan detected in 2 s, unknown device and write in under 1 s |
| Remote site link not encrypted | Plant commands can be read or changed in transit | Over WireGuard, the WAN showed only encrypted traffic |
| Spoofed email | Fake "urgent update" emails target operators | A spoofed "PLC firmware update" email failed DMARC and was flagged for quarantine |

## 3. Option A: open-source segmentation and monitoring

**Design:** a firewall appliance running nftables (or OPNsense) separates IT, DMZ, and OT. Office staff read plant data from a historian in the DMZ. A sensor running Zeek receives a copy of OT traffic from a network tap. WireGuard links the pump station. A response script is installed in alert-only mode.

| Pros | Cons |
|---|---|
| Largest risk reduction for the cost: blocks the office-to-PLC path | Needs someone who can maintain Linux, Zeek, and firewall rules |
| No licence fees. All tools are open source | No vendor support line. Problems are fixed in-house |
| Every rule and detection can be read and audited | Detection quality depends on in-house tuning |
| Proven in the lab: 27 health checks, 8 documented fixes | Alerts must be reviewed by staff, or they are wasted |

**Cost at published prices:**

| Item | Example | Price |
|---|---|---|
| Firewall appliance | Protectli Vault, 4 port | from $299 ([protectli.com](https://protectli.com/)) |
| Sensor computer | Protectli Vault, 2 port | from $279 ([protectli.com](https://protectli.com/)) |
| Network tap for the sensor | Dualcomm ETAP-2003 | $209.95 ([dualcomm.com](https://dualcomm.com/products/usb-powered-10-100-1000base-t-network-tap)) |
| Software | Zeek, nftables, WireGuard, Python | $0 |
| **Hardware total** | | **about $790** |
| Staff time | Install, tune, weekly review | Estimate needed for the site. Not measured |

## 4. Option B: commercial firewall and OT monitoring

**Design:** an industrial firewall from a major vendor separates the networks. A commercial OT network detection and response product watches traffic and learns normal behaviour. The vendor or a partner provides support and, optionally, round-the-clock alert monitoring.

| Pros | Cons |
|---|---|
| Vendor support, updates, and protocol coverage beyond Modbus | Prices are not published. Annual licences add ongoing cost |
| Learns normal behaviour without in-house data science | Less visibility into exactly why something was flagged |
| Optional managed monitoring for sites with no security staff | Dependence on one vendor |
| Asset inventory and reports built in | Longer buying process |

**Cost:** quote required for the firewall, the monitoring product, and any managed service. A fair comparison needs at least two written quotes.

## 5. Recommendation

**Start with Option A.** It closes the biggest risk, the direct office-to-PLC path, at a known hardware cost of about $790, and it gives the plant visibility within days. Get written quotes for Option B at the same time. If the plant cannot commit staff to review alerts every week, move the monitoring part to Option B with a managed service, and keep the segmentation.

**First three steps:**
1. Record one week of normal traffic before changing anything, so the firewall rules match real use.
2. Install the firewall in front of the OT network with a written rollback plan, during a planned maintenance window.
3. Add the tap and Zeek sensor in listen-only mode, then tune alerts for two weeks before anyone relies on them.

## 6. Risks of this recommendation

| Risk | How it is reduced |
|---|---|
| A wrong automatic block cuts operators off from the process | Response stays alert-only for OT. PLC and operator screens are allowlisted |
| False alarms lead staff to ignore alerts | Two-week tuning period. Each false alarm is recorded and fixed, as in the lab |
| A firewall change interrupts plant traffic | Change only in maintenance windows, test with the health check, keep a rollback plan |
| Devices inside OT can still talk to each other | Zeek still detects it. Blocking it needs managed switches, a later phase |
| Key staff leave | Deployment guide, health checklist, and tickets are written down |

## 7. Limits of this proposal

The lab used simulated equipment on one computer. A real site survey is needed for device counts, cabling, and staff time before final costs can be given.
