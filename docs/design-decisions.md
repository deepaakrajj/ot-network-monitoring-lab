# Design decisions

Why each main part of the lab was chosen, what else was considered, and what the choice costs.

## Network separation: Purdue model with a DMZ

**Chose:** three zones, IT, DMZ, and OT, with office staff reading plant data from a historian in the DMZ.
**Considered:** a two-zone design with a firewall rule letting IT read the PLC directly.
**Why:** if an office PC is compromised, a direct rule hands the attacker a path to the PLC. With a DMZ, the attacker must also break into the historian, which only reads data. The Purdue model is also the reference most plant engineers use.
**Cost:** one more server to maintain, and data reaches the office a few seconds late.

## Firewall: nftables with default deny

**Chose:** nftables, blocking everything between zones except three listed paths.
**Considered:** iptables (the first version), or a firewall distribution such as OPNsense.
**Why:** nftables has named sets with timeouts built in, so the responder adds an address with an expiry in one command and nothing has to clean it up. The rules are one readable text file kept in Git. OPNsense would add a web interface but is harder to automate inside Docker.
**Cost:** no graphical interface. Changes need someone comfortable with the command line.

## Rules matched by IP address, not interface name

**Chose:** firewall rules that match addresses.
**Why:** Docker gave the firewall's interfaces a different order after a rebuild (eth0 became IT once, then DMZ). Rules tied to interface names would have silently applied to the wrong zone.
**Cost:** addresses must stay fixed, so every container has a static address in `docker-compose.yml`.

## Sensor: Zeek, listening only

**Chose:** Zeek on the IT and OT networks, with custom detection scripts.
**Considered:** Suricata, a signature-based intrusion detection system.
**Why:** Zeek writes structured logs for every connection and understands Modbus, including function codes such as reads and writes. Those logs feed both the rule detections and the AI model. Suricata is stronger at matching known attack signatures, but most OT attacks use normal commands, so the useful question is "is this host allowed to send this command?", which fits Zeek's scripting better.
**Cost:** detections are custom scripts that must be written and tuned in-house.

## Sensor placement: on the OT network, before encryption

**Chose:** the OT sensor listens inside the main site, before traffic enters the WireGuard tunnel.
**Why:** a sensor on the WAN link would see only encrypted traffic. The lab proved this: the WAN showed UDP 51820 only, while the OT sensor read every Modbus command.
**Cost:** each site needs its own sensor to see its own traffic.

## Response: alert-only by default, with an allowlist

**Chose:** the responder logs what it would block unless block mode is switched on. The PLC and operator screens can never be blocked.
**Considered:** blocking automatically on every alert.
**Why:** in a plant, a wrong block can cut operators off from a running process, which is a safety problem, not just downtime. Two layers protect plant equipment: the responder skips allowlisted addresses, and the firewall ignores the blocklist for them.
**Cost:** an attack from a compromised operator screen is detected but not stopped automatically. A person has to act, which is why the runbook exists.

## Blocks expire on their own

**Chose:** every block has a timeout, 10 minutes by default.
**Why:** a forgotten block on a false alarm could break a legitimate connection for days. Expiry limits the damage from a wrong decision.
**Cost:** a real attacker could return after the timeout, so blocks are a stopgap until a person investigates.

## AI: one Isolation Forest per device

**Chose:** an unsupervised model for each device, trained only on normal traffic.
**Considered:** one model for the whole network, or a supervised classifier.
**Why:** plant devices are very regular, and each has its own normal pattern. A shared model would treat the HMI's 30 connections a minute and the workstation's 6 as the same kind of normal. A supervised classifier needs labelled attack data, which a plant usually does not have. Isolation Forest needs only normal traffic and is fast enough to retrain every minute.
**Cost:** it gives a score, not a reason, so an analyst still has to work out why a window was flagged.

## AI retraining excludes flagged windows

**Chose:** when the model retrains on recent traffic, it leaves out windows it flagged.
**Why:** the poisoning test showed that naive retraining learned the first data transfer as normal and then missed the second one completely. Excluding flagged windows kept both detected.
**Cost:** a real change that happens to be flagged is never learned automatically. A person has to confirm it is normal.

## Site link: WireGuard with static routes

**Chose:** WireGuard between the firewall and the Site B router, with fixed routes.
**Considered:** an IPsec VPN, or dynamic routing.
**Why:** WireGuard is a short configuration with modern encryption and is built into the Linux kernel, which Docker Desktop includes. With two sites, static routes are simpler to read and check than a routing protocol.
**Cost:** each new site needs its routes and keys added by hand.

## Packaging: Docker Compose on one computer

**Chose:** every device as a container on one computer, started with one script.
**Considered:** separate virtual machines.
**Why:** anyone can rebuild the whole lab with three commands. The clean install test passed on the first attempt.
**Cost:** Docker bridges are not real switches or VLANs, and there are no real plant timing or hardware limits.
