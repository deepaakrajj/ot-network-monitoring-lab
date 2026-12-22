# Site B over a WAN tunnel

Site B is a remote pump station with its own PLC. It connects to the main site over a WireGuard tunnel across a simulated WAN.

```mermaid
flowchart LR
  subgraph MAIN["Main site"]
    HMIB["HMI-B<br/>10.10.20.21"] --> FW{{"Firewall<br/>wg0 10.99.0.1"}}
    ZOT["Zeek OT sensor"] -. "listens" .- HMIB
  end
  subgraph WAN["WAN 192.0.2.0/24"]
    T(["Encrypted UDP 51820"])
  end
  subgraph SB["Site B 10.30.10.0/24"]
    SR{{"Site B router<br/>wg0 10.99.0.2"}} --> PLCB["Site B PLC<br/>10.30.10.10"]
  end
  FW --- T --- SR
```

## LAN, WAN, VLAN

| Term | Meaning | In this lab |
|---|---|---|
| LAN | Local network inside one site | IT, DMZ, OT, Site B networks |
| WAN | Link between sites, often over a provider network | `wan_net`, 192.0.2.0/24 |
| VLAN | One switch split into separate LANs with 802.1Q tags | Not used. Separate Docker bridges do the same job without tags |

## Routes

| Device | Route added | Why |
|---|---|---|
| HMI-B | 10.30.0.0/16 via 10.10.20.254 | Send Site B traffic to the firewall |
| Firewall | 10.30.10.0/24 dev wg0 | Send it into the tunnel |
| Site B router | 10.10.0.0/16 dev wg0 | Send replies back through the tunnel |
| Site B PLC | 10.10.0.0/16 via 10.30.10.254 | Send replies to the Site B router |

HMI-B traffic crosses the OT bridge before it is encrypted, so the Zeek OT sensor can read the Modbus messages.

## Results (2026-12-22 02:34)

| Check | Result |
|---|---|
| WireGuard handshake | 1 min 15 s before the test |
| Tunnel traffic | 62.25 KiB received, 89.32 KiB sent |
| What the WAN link shows | Only UDP 51820 between 192.0.2.10 and 192.0.2.20 |
| Zeek OT, HMI-B to Site B PLC | 35 connections, `modbus`, state `SF` |
| Zeek OT, Modbus | 37 `READ_HOLDING_REGISTERS` requests, 37 responses |
| Site B PLC to main PLC | Blocked |
| Firewall and Site B router rules | 195 packets each on the allow rule |

Evidence: `docs/evidence/04b-siteb.txt`

## Firewall rules

- Main firewall: accepts WireGuard only from 192.0.2.20, and forwards only HMI-B to the Site B PLC on port 502.
- Site B router: default deny. Accepts WireGuard only from 192.0.2.10, and forwards only HMI-B to the Site B PLC on port 502.

## Limits

- Both sites run on one computer. There is no real provider network, delay, or packet loss.
- Keys are generated locally and are not stored in Git.
