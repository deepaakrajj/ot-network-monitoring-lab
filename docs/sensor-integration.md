# Adding the sensor to a running network

Zeek was added after the IT, DMZ, and OT networks were already running. The PLC and HMI were not stopped or changed.

## Before

```mermaid
flowchart LR
  WS["IT workstation"] --> FW{{"Firewall"}}
  FW --> HIST["DMZ historian"]
  HIST --> FW
  FW --> PLC["PLC"]
  HMI["HMI"] --> PLC
```

## After

```mermaid
flowchart LR
  WS["IT workstation"] --> FW{{"Firewall"}}
  FW --> HIST["DMZ historian"]
  HIST --> FW
  FW --> PLC["PLC"]
  HMI["HMI"] --> PLC
  ZIT["Zeek IT sensor"] -. "copy of br-it traffic" .- WS
  ZOT["Zeek OT sensor"] -. "copy of br-ot traffic" .- PLC
```

The sensors only listen. They have no IP address on the lab networks and cannot send traffic into them.

## Sensor vs SPAN vs tap

| Method | How it gets traffic | Weak point |
|---|---|---|
| SPAN port | Switch copies traffic to a monitor port | Switch may drop copies when busy |
| Network tap | Hardware on the cable copies traffic | Costs money, needs install time |
| This lab | Zeek listens on the Docker bridge | Closest to SPAN. Only sees its own bridge |

## Proof nothing broke

- HMI polling continued while the sensor was added. Zeek's first minute recorded 30 Modbus requests and 30 responses. See `docs/screenshots/04-zeek-ot-logs.png`.
- Health check after tuning: see `docs/evidence/02-healthcheck-after-tuning.txt`.

## Tuning: capture loss

Test: 6 downloads of 300 MB between two temporary containers on the IT network.

| | Before | After |
|---|---|---|
| Zeek setting | default snaplen | `Pcap::snaplen=65535` |
| Packets processed | 38,902 | 41,925 |
| Kernel drops | 0 | 0 |
| Gaps / acks | 4,889 / 5,396 | 0 / 7,248 |
| Capture loss | **90.6%** | **0.0%** |
| Zeek notice | `CaptureLoss::Too_Much_Loss` | none |

Cause: virtual network interfaces merge packets into large ones. They were bigger than Zeek's default capture size, so Zeek kept only part of each packet and could not follow the data. The kernel delivered every packet, which is why kernel drops stayed at 0.

Evidence: `docs/evidence/02-capture-loss-before.txt`, `docs/evidence/02-capture-loss-after.txt`
