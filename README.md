# OT Network Monitoring Lab

A small industrial network in Docker. It separates IT, DMZ, and OT using the Purdue model, monitors traffic with Zeek, and blocks direct IT to OT access with a default-deny firewall.

Everything runs locally. No ports are published, and the lab networks have no internet access.

## Plain-language overview

### What each part stands for

| In the lab | Real world | What it does |
|---|---|---|
| PLC (`plc`) | Plant controller, a small rugged computer next to the machines | Runs the pump and tank. Has no login, so it obeys anyone who can reach it |
| HMI (`hmi`) | Operator screen in the control room | Shows the tank level and lets operators change settings |
| Historian (`historian`) | Data server | Copies plant readings so office staff can view them without touching the PLC |
| IT workstation (`it-workstation`) | Office PC | Email, reports, web. The most likely target for phishing |
| Attacker (`attacker`) | A phished office PC | Sits on the office network, used only for lab test traffic |
| Firewall (`firewall`) | Gatekeeper between networks | Decides which network may talk to which |
| Site B router and PLC | A remote pump station | A second site, joined by an encrypted link |
| Zeek sensors | Security cameras for network traffic | Watch and record. They cannot block anything |
| Responder (`responder`) | A guard who locks a door when the cameras raise an alert | Blocks a suspicious PC at the firewall |
| AI detector | A guard who knows what normal looks like | Flags unusual behaviour that no written rule covers |

### The three networks

```
Office (IT)   ->   Buffer zone (DMZ)   ->   Plant (OT)
office PCs         historian                PLC, HMI
```

Office PCs cannot talk to the PLC. They talk only to the historian, and only the historian talks to the PLC. A phished office PC therefore cannot reach plant equipment directly.

### What this project shows

1. **Separation works.** Office PC to PLC is blocked, and the office still receives plant data.
2. **The sensors see attacks.** A search for plant devices, an unknown device joining, and an unapproved setting change were each detected within 2 seconds.
3. **AI catches what rules miss.** A plant screen quietly sending data out was detected within about a minute.
4. **Response is careful.** A suspicious office PC was blocked within a second of the alert, but the PLC and operator screens are never blocked automatically, because cutting operators off a running plant is unsafe.
5. **The remote site is protected.** Anyone watching the link between sites sees only encrypted traffic.
6. **Also covered.** Email header checks for spoofed messages, and the same monitoring idea on AWS.

## Network

```mermaid
flowchart LR
  subgraph IT["IT, Purdue Level 4, 10.10.40.0/24"]
    WS["IT workstation<br/>10.10.40.10"]
  end
  subgraph DMZ["DMZ, Level 3.5, 10.10.35.0/24"]
    HIST["Historian<br/>10.10.35.10"]
  end
  subgraph OT["OT, Levels 1-2, 10.10.20.0/24"]
    HMI["HMI<br/>10.10.20.20"]
    PLC["PLC<br/>10.10.20.10"]
  end
  FW{{"Firewall<br/>.254 in each zone"}}
  WS -->|"HTTP 8080"| FW
  FW --> HIST
  HIST -->|"Modbus 502"| FW
  FW --> PLC
  HMI -->|"Modbus 502"| PLC
  WS -. "blocked" .-x PLC
  ZIT["Zeek IT sensor"] -. "listens" .- IT
  ZOT["Zeek OT sensor"] -. "listens" .- OT
```

| Component | Role |
|---|---|
| PLC | Simulated water tank controller, Modbus TCP server |
| HMI | Reads the PLC every 2 seconds |
| Historian | Reads the PLC every 5 seconds, serves values to IT |
| IT workstation | Reads the historian every 10 seconds |
| Firewall | Routes between zones, default deny |
| Zeek (2) | Passive sensors on the IT and OT bridges, similar to a SPAN port |

**Tools:** Docker Compose, Zeek 8.0, nftables, WireGuard, tcpdump, Python, pymodbus 3.8.6, AWS CloudFormation, VPC Flow Logs, scikit-learn

## Setup

```bash
git clone https://github.com/deepaakrajj/ot-network-monitoring-lab.git
cd ot-network-monitoring-lab
./scripts/setup.sh
```

Needs Docker with Compose. Built on Windows 11, WSL2 Ubuntu, and Docker Desktop. Full steps, tests, and troubleshooting: [deployment guide](docs/deployment-guide.md).

## Results

### Baseline: 5 minutes of normal traffic

| Source | Destination | Port | Connections |
|---|---|---|---|
| HMI | PLC | 502 (Modbus) | 150 |
| Historian | PLC | 502 (Modbus) | 60 |
| IT workstation | Historian | 8080 (HTTP) | 30 |

All 210 Modbus requests were `READ_HOLDING_REGISTERS`, and all 210 got a response. There were no writes. Full output: [05-baseline.txt](docs/evidence/05-baseline.txt)

### Firewall: before and after

| Path | Before | After |
|---|---|---|
| IT workstation to PLC :502 | Open | **Blocked** |
| IT workstation to historian :8080 | Open | Open |
| Historian to PLC :502 | Open | Open |
| HMI to PLC :502 (same network) | Open | Open |

The firewall dropped 3 packets from the blocked attempt. The Zeek IT sensor still recorded it, with state `S0` (no reply) instead of `SF` (normal connection).

![Firewall before and after](docs/screenshots/08-firewall-before-after.png)

### Sensor tuning

Under a 1.8 GB test transfer, Zeek missed 90.6% of traffic with 0 kernel drops. Raising its capture size (`Pcap::snaplen=65535`) brought loss to 0.0%. Details: [sensor-integration.md](docs/sensor-integration.md)

### Detections

| Test (lab-only traffic) | Alert | Delay |
|---|---|---|
| Port scan, IT laptop toward PLC | `Lab::Port_Scan` | 2 s |
| Temporary device joins OT | `Lab::Unknown_Device` | under 1 s |
| Modbus write from that device | `Lab::Unauthorized_Modbus_Write` | under 1 s |

One real false positive (a maintenance test flagged as an unknown device) was found and tuned out. Details: [detections.md](docs/detections.md)

### Site B over WAN

A second site connects through a WireGuard tunnel. The WAN link showed only encrypted UDP 51820, while the Zeek OT sensor read 37 Modbus requests and 37 responses from the main site HMI to the Site B PLC. The reverse path is blocked. Details: [site-b.md](docs/site-b.md)

### Automated response

Alert-only by default. In block mode, the responder blocked a scanning host 0.448 s after the Zeek alert (2.51 s after the scan started), with automatic expiry. Normal Modbus polling kept working, the allowlisted HMI was never blocked, and manual unblock is logged. Details: [response.md](docs/response.md)

### Email header checks

A header checker scores SPF, DKIM, DMARC, and From vs Reply-To, then recommends deliver, hold, or quarantine. On 4 sample headers it quarantined a spoofed "PLC firmware update", held a vendor bank-details change, and did not flag a forwarded newsletter that failed SPF but passed DMARC. Details: [email.md](docs/email.md)

### AWS VPC and Flow Logs

A CloudFormation stack built a VPC with public and private subnets, security groups, and Flow Logs, with no NAT Gateway and no public IPs. A detection script on the Flow Logs raised an alert for 2 rejected Modbus (port 502) connections. The stack ran about 8 minutes on Free plan credits and was deleted. Details: [aws.md](docs/aws.md)

### AI detection

A per-device Isolation Forest on 1-minute Zeek windows caught a slow data transfer from the HMI that no Zeek rule covered: 8 of 8 test windows, 0 false alarms, first alert 49-68 s after start. Naive retraining was poisoned and missed the second transfer; excluding flagged windows kept it detected. In a live test the responder blocked the IT workstation 0.014 s after the AI alert and skipped the allowlisted HMI. Details: [ai.md](docs/ai.md)

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| Containers could reach the internet with masquerade off | Bridge gateway still gave containers a way out | Set `inhibit_ipv4` on all three bridges |
| `internal: true` broke IT to OT routing | Docker adds DROP rules for traffic leaving the bridge subnet | Removed `internal: true` |
| `pull access denied for ot-lab-firewall` | Local image was not built yet | Run `docker compose up -d --build` first |
| Interface order changed after a rebuild | Docker does not keep eth0, eth1, eth2 in a fixed order | Firewall rules match IP addresses |
| Zeek reported 90.6% capture loss, kernel reported 0 drops | Packets larger than Zeek capture size | Set `Pcap::snaplen=65535` |
| Isolation Forest missed every test transfer | Identical normal windows gave the model nothing to split on | Train with small random noise on extra copies |
| Planned new device raised an unknown device alert | Zeek reads its device list only at startup | Update list, restart Zeek, then add device |

Details: [problems.md](docs/problems.md)

## Operations

- [Customer folder](docs/customer/README.md): health report, deployment plan, tickets, checklist
- [Demo plan](docs/demo-plan.md): 3-minute walkthrough script
- [Deployment guide](docs/deployment-guide.md)
- [Health checklist](docs/health-checklist.md), automated by `scripts/healthcheck.sh`
- [Support tickets](docs/support-tickets.md) from real problems in this build

## Limits

- The PLC is simulated. No real industrial hardware was used.
- Docker bridges separate the networks. No 802.1Q VLANs are configured.
- The firewall only controls traffic between zones, not devices inside OT.
- It filters by address and port, so it cannot tell a Modbus read from a write.
- Detection tests use lab-only traffic: a port scan, a Modbus write of the existing setpoint, and a temporary device. No exploits were used.
- `scripts/test-step1.sh` was written before the firewall rules. Its IT to OT test now fails by design.
