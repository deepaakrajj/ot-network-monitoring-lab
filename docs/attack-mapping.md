# MITRE ATT&CK mapping

Each lab detection mapped to MITRE ATT&CK techniques. IDs checked against attack.mitre.org, ATT&CK content v20.1, on 22 December 2026.

ATT&CK for ICS describes attacks on industrial control systems. ATT&CK Enterprise describes attacks on regular IT systems. This lab touches both, so both are listed.

## Detections

| Lab detection | ATT&CK for ICS | ATT&CK Enterprise | Why it fits |
|---|---|---|---|
| `Lab::Port_Scan`: one host tries 15 address and port pairs in 1 minute | T0846 Remote System Discovery | T1046 Network Service Discovery | The test host scanned 50 ports on the PLC to find services |
| `Lab::Unknown_Device`: a source not in the device list | T0864 Transient Cyber Asset, T0848 Rogue Master | - | A device that joins the plant network unannounced, such as a contractor laptop. When it then sends commands to the PLC, it acts as a rogue master |
| `Lab::Unauthorized_Modbus_Write`: a Modbus write from a host not approved to write | T1692.001 Unauthorized Message: Command Message, T0836 Modify Parameter | - | The test device sent a write command that changed a setpoint register |
| AI `AI::Anomaly`: slow data transfer from a known device | T0882 Theft of Operational Information | T1048 Exfiltration Over Alternative Protocol | The HMI sent data to a new host over a non-standard port. The test used random bytes, not real plant data |
| Email checker: spoofed sender, Reply-To mismatch | - | T1566 Phishing | The spoofed "PLC firmware update" email tried to trick an operator. The checker reads headers only, so it cannot see attachments |
| AWS Flow Logs: rejected connections to port 502 | T0846 Remote System Discovery | T1046 Network Service Discovery | Repeated attempts to reach a Modbus port that the security group blocks |

Note: older versions of ATT&CK for ICS listed "Unauthorized Command Message" as T0855. In v20.1 it is T1692.001.

## Gaps: what the lab does not detect

| Technique | Why it is not covered |
|---|---|
| T0829 Loss of View | If a device goes silent, it produces no traffic window, so the AI model has nothing to score. A "no data" check would be needed |
| T0842 Network Sniffing | Passive listening sends no traffic, so a network sensor cannot see it |
| T0836 Modify Parameter from an approved writer | Writes from hosts in `modbus_writers` are trusted. If an approved HMI is compromised, its writes raise no rule alert |
| T0848 Rogue Master using a copied address | The unknown device rule checks addresses only. A device that copies a known address is not flagged |
| Encrypted command traffic | Zeek reads Modbus because it is unencrypted. Encrypted plant protocols would need decryption or endpoint logs |

## Sources

- ATT&CK for ICS techniques: https://attack.mitre.org/techniques/ics/
- Network Service Discovery (T1046): https://attack.mitre.org/techniques/T1046
- Phishing: Spearphishing Attachment (T1566.001): https://attack.mitre.org/techniques/T1566/001/
