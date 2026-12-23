# OT Network Monitoring Lab

[![checks](https://github.com/deepaakrajj/ot-network-monitoring-lab/actions/workflows/checks.yml/badge.svg)](https://github.com/deepaakrajj/ot-network-monitoring-lab/actions/workflows/checks.yml)

A small industrial plant network, built in Docker, that shows how to separate, monitor, and protect plant equipment. It separates office, buffer zone, and plant networks using the Purdue model, watches traffic with two Zeek sensors, detects suspicious activity with rules and with machine learning, and can block a suspicious computer automatically without ever blocking plant equipment.

Everything runs on one computer. No ports are published, and the lab networks have no internet access.

## Plain-language overview

### What each part stands for

| In the lab | Real world | What it does |
|---|---|---|
| PLC (`plc`) | Plant controller, a small rugged computer next to the machines | Runs the pump and tank. It has no login, so it obeys anyone who can reach it |
| HMI (`hmi`) | Operator screen in the control room | Shows the tank level and lets operators change settings |
| Historian (`historian`) | Data server | Copies plant readings so office staff can view them without touching the PLC |
| IT workstation (`it-workstation`) | Office PC | Email, reports, web. The most likely target for phishing |
| Test host (`attacker`) | A phished office PC | Sits on the office network. Used only to send lab test traffic |
| Firewall (`firewall`) | Gatekeeper between networks | Decides which network may talk to which |
| Site B router and PLC | A remote pump station | A second site, joined by an encrypted link |
| Zeek sensors | Security cameras for network traffic | Watch and record. They cannot block anything |
| AI detector | A guard who knows what normal looks like | Flags unusual behaviour that no written rule covers |
| Responder (`responder`) | A guard who locks a door when the cameras raise an alert | Blocks a suspicious PC at the firewall |

### What this project shows

1. **Separation works.** Office PCs cannot reach the PLC, but office staff still receive plant data through the historian.
2. **The sensors see attacks.** A search for plant devices, an unknown device joining, and an unapproved setting change were each detected within 2 seconds.
3. **AI catches what rules miss.** A plant screen quietly sending data out was detected within about a minute.
4. **Response is careful.** A suspicious office PC was blocked within a second of the alert. The PLC and operator screens are never blocked automatically, because cutting operators off a running plant is unsafe.
5. **The remote site is protected.** Anyone watching the link between sites sees only encrypted traffic.
6. **Also covered.** Email header checks for spoofed messages, and network monitoring on AWS.

## Network

```mermaid
flowchart LR
  subgraph IT["IT · Purdue level 4 · 10.10.40.0/24"]
    WS["IT workstation<br/>.10"]
    TH["Test host<br/>.66"]
  end
  FW{{"Firewall<br/>nftables<br/>default deny"}}
  subgraph DMZ["DMZ · level 3.5 · 10.10.35.0/24"]
    HIST["Historian<br/>.10"]
  end
  subgraph OT["OT · levels 1-2 · 10.10.20.0/24"]
    HMI["HMI .20"]
    HMIB["HMI for Site B .21"]
    PLC["PLC .10"]
  end
  subgraph SB["Site B pump station · 10.30.10.0/24"]
    SBR{{"Site B router"}}
    PLCB["Site B PLC .10"]
  end
  IT --- FW
  FW --- DMZ
  FW --- OT
  FW ===|"WireGuard over WAN<br/>192.0.2.0/24"| SBR
  SBR --- PLCB
  HMI -->|"Modbus 502"| PLC
```

Every connection between zones passes through the firewall, which blocks everything that is not explicitly allowed:

| From | To | Allowed |
|---|---|---|
| IT network | Historian, port 8080 | Yes |
| Historian | PLC, port 502 (Modbus) | Yes |
| HMI for Site B | Site B PLC, port 502, through the WireGuard tunnel | Yes |
| IT network | PLC or anything else in OT | **No** |
| Site B | Main site | **No** |
| Anything | Internet | **No** |

### Containers

| Container | Address | Role |
|---|---|---|
| `plc` | 10.10.20.10 | Simulated water tank controller, Modbus TCP server |
| `hmi` | 10.10.20.20 | Reads the PLC every 2 seconds |
| `hmi-siteb` | 10.10.20.21 | Reads the Site B PLC every 2 seconds |
| `historian` | 10.10.35.10 | Reads the PLC every 5 seconds and serves the values to IT |
| `it-workstation` | 10.10.40.10 | Reads the historian every 10 seconds |
| `attacker` | 10.10.40.66 | Test host, idle until a test script uses it |
| `firewall` | .254 in IT, DMZ, and OT, 192.0.2.10 on the WAN | Routes between zones, runs the WireGuard tunnel |
| `siteb-router` | 192.0.2.20 on the WAN, 10.30.10.254 | Site B end of the tunnel, default deny |
| `siteb-plc` | 10.30.10.10 | Site B controller |
| `zeek-it`, `zeek-ot` | No address | Listen on the IT and OT networks, similar to a switch monitor (SPAN) port |
| `responder` | Shares the firewall's network | Reads alerts and updates the firewall blocklist |

### How detection and response work

```mermaid
flowchart LR
  T["Lab traffic"] --> Z["Zeek sensors<br/>IT and OT"]
  Z -->|"rule alerts"| R["Responder"]
  Z -->|"connection logs"| A["AI detector<br/>Isolation Forest"]
  A -->|"anomaly alerts"| R
  R -->|"allowlisted?<br/>skip"| L["Action log"]
  R -->|"alert-only mode<br/>log only"| L
  R -->|"block mode<br/>timed block"| F["Firewall blocklist"]
  F --> L
```

The responder is **alert-only by default**. Block mode has to be switched on, and the PLC and operator screens are on an allowlist that is never blocked.

**Tools:** Docker Compose, Zeek 8.0, nftables, WireGuard, tcpdump, Python, pymodbus 3.8.6, scikit-learn, AWS CloudFormation, VPC Flow Logs

## Setup

```bash
git clone https://github.com/deepaakrajj/ot-network-monitoring-lab.git
cd ot-network-monitoring-lab
./scripts/setup.sh
```

Needs Docker with Compose. Built and tested on Windows 11 with WSL2 Ubuntu and Docker Desktop. The script builds everything, starts 12 containers, and finishes with a 27-point health check. Full steps, tests, and troubleshooting: [deployment guide](docs/deployment-guide.md).

Every push also runs 9 automated checks on GitHub: script linting, Python, Docker Compose, firewall rules, the Zeek script, the AWS template, documentation links, the email checker's verdicts, and a rerun of the AI experiment on the recorded data to confirm the published results.

## Results

All numbers below are real output from this lab. Evidence files and screenshots are listed in [docs/evidence](docs/evidence/README.md).

### Baseline: 5 minutes of normal traffic

| Source | Destination | Port | Connections |
|---|---|---|---|
| HMI | PLC | 502 (Modbus) | 150 |
| Historian | PLC | 502 (Modbus) | 60 |
| IT workstation | Historian | 8080 (HTTP) | 30 |

All 210 Modbus requests were reads (`READ_HOLDING_REGISTERS`), and all 210 got a response. There were no writes.

### Firewall: before and after

| Path | Before | After |
|---|---|---|
| IT workstation to PLC, port 502 | Open | **Blocked** |
| IT workstation to historian, port 8080 | Open | Open |
| Historian to PLC, port 502 | Open | Open |
| HMI to PLC, port 502 (same network) | Open | Open |

The firewall dropped the blocked attempt, and the Zeek IT sensor still recorded it with state `S0` (no reply) instead of `SF` (normal connection). This test was first run with iptables. The firewall was later moved to nftables and gave the same result.

![Firewall before and after](docs/screenshots/08-firewall-before-after.png)

### Sensor tuning

During a 1.8 GB test transfer, Zeek missed 90.6% of the traffic even though the kernel dropped nothing. Raising Zeek's capture size (`Pcap::snaplen=65535`) brought the loss to 0.0%. Details: [sensor-integration.md](docs/sensor-integration.md)

### Rule-based detections

| Test (lab traffic only) | Alert | Time to alert |
|---|---|---|
| Port scan from the test host toward the PLC | `Lab::Port_Scan` | 2 s |
| Temporary device joins the OT network | `Lab::Unknown_Device` | under 1 s |
| Modbus write from that device | `Lab::Unauthorized_Modbus_Write` | under 1 s |

One real false alarm, a maintenance test flagged as an unknown device, was found and tuned out. Each detection is mapped to MITRE ATT&CK in [attack-mapping.md](docs/attack-mapping.md). Details: [detections.md](docs/detections.md)

### Site B over a WAN

A second site connects through a WireGuard tunnel. On the WAN link, only encrypted UDP traffic on port 51820 was visible. Inside the main site, the Zeek OT sensor still read 37 Modbus requests and 37 responses between the Site B HMI and the Site B PLC. Traffic from Site B into the main site is blocked. Details: [site-b.md](docs/site-b.md)

### Automated response

In block mode, the responder blocked the scanning test host 0.448 s after the Zeek alert, 2.51 s after the scan started. The block expired on time, normal Modbus polling kept working, the allowlisted HMI was never blocked, and every action, including a manual unblock, was logged. Details: [response.md](docs/response.md)

### AI detection

A separate Isolation Forest model for each device, trained on 1-minute summaries of Zeek connection logs, caught a slow data transfer from the HMI that no Zeek rule covered: 8 of 8 test windows, 0 false alarms, first alert 49-68 s after the transfer began. When the model was naively retrained on recent traffic, it learned the transfer as normal and missed the second one. Retraining only on windows it had not flagged kept both detected. In a live test, the responder blocked the IT workstation 0.014 s after the AI alert and skipped the allowlisted HMI. Details: [ai.md](docs/ai.md)

### Email header checks

A script scores SPF, DKIM, DMARC, and From vs Reply-To in email headers, then recommends deliver, hold, or quarantine. Of 4 sample headers, it quarantined a spoofed "PLC firmware update", held a vendor's change of bank details for review, and correctly passed a forwarded newsletter that failed SPF but passed DMARC. Details: [email.md](docs/email.md)

### AWS VPC and Flow Logs

A CloudFormation stack built a VPC with public and private subnets, security groups, and Flow Logs, with no NAT Gateway and no public IP addresses. A detection script on the Flow Logs raised an alert for 14 rejected Modbus (port 502) connections in the first run and 2 in the second. The stack ran about 8 minutes on Free plan credits and was then deleted. Details: [aws.md](docs/aws.md)

## Problems solved

Every problem below happened during this build and is written up as a support ticket with cause, fix, and time to resolve.

| # | Problem | Fix |
|---|---|---|
| 1 | Lab containers could reach the internet | Removed the bridge gateway addresses (`inhibit_ipv4`) |
| 2 | A Docker setting meant to block the internet also broke routing | Found the Docker rule responsible with `iptables-save` and used fix 1 instead |
| 3 | A test container could not start because its image was not built | Build images first. Now part of `scripts/setup.sh` |
| 4 | Zeek missed 90.6% of heavy traffic | Raised Zeek's capture size |
| 5 | A maintenance test raised a false unknown device alert | Reserved a small address range for maintenance tests |
| 6 | A planned new device raised an unknown device alert | Changed the order: update Zeek's device list, restart Zeek, then add the device |
| 7 | The AI model flagged nothing | Trained on extra copies with small random noise, because identical windows gave it nothing to learn from |
| 8 | Docker stopped responding after a test environment was removed | Restarted Docker Desktop. Turn off its WSL integration before removing a distribution |

Details: [support-tickets.md](docs/support-tickets.md)

## Documentation

| Document | What it covers |
|---|---|
| [Customer folder](docs/customer/README.md) | Health report, design proposal, deployment plan, tickets, checklist |
| [Deployment guide](docs/deployment-guide.md) | Install, tests, response mode, rule changes, rollback |
| [Threat model](docs/threat-model.md) | What could go wrong, what stops or detects it, and the risk that is left |
| [Design decisions](docs/design-decisions.md) | Why each part was chosen, what else was considered, and the trade-offs |
| [Incident response runbook](docs/runbook.md) | What to do when each alert fires, with OT safety rules |
| [ATT&CK mapping](docs/attack-mapping.md) | Each detection mapped to MITRE ATT&CK for ICS and Enterprise, plus known gaps |
| [Health checklist](docs/health-checklist.md) | What each of the 27 automatic checks means |
| [Clean install test](docs/clean-install-test.md) | Fresh Ubuntu, guide only: worked on the first attempt |
| [Demo plan](docs/demo-plan.md) | 3-minute walkthrough script |
| [Evidence index](docs/evidence/README.md) | Every evidence file and screenshot |

## Limits

- The PLC is simulated. No real industrial hardware was used.
- Separate Docker networks stand in for VLANs. No 802.1Q VLAN tags are configured.
- The sensors listen on Docker networks, which is similar to a switch monitor port, not a physical network tap.
- The firewall controls traffic between zones only. It cannot block two devices inside the OT network from talking to each other.
- The firewall filters by address and port, so it cannot tell a Modbus read from a write. Zeek can.
- The AI models were trained on 15 minutes of traffic. A real site would need days, covering shift changes and maintenance.
- All tests used lab traffic only: a port scan, a Modbus write of a value already set, a temporary device, and test data transfers. No exploits were used.
