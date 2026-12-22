# Problems hit

## 1. Lab containers could reach the internet
- Symptom: firewall container pinged 1.1.1.1 with 0% loss, even with bridge masquerade off.
- Environment: Docker Desktop 29.10.1 on WSL2.
- Tried: internal: true. Internet blocked, but IT to OT routing went to 100% loss.
- Root cause of routing failure: internal networks add DOCKER-INTERNAL rules that drop packets whose source or destination is outside the bridge subnet. With bridge-nf-call-iptables=1, these rules also apply to bridged traffic, so routed IT to OT packets were dropped.
- Evidence: DROP rules seen with iptables-save on a test internal network.
- Fix: removed internal: true, set inhibit_ipv4 on all three bridges.
- Result: 3 internet tests at 100% loss, IT to OT ping at 0% loss.
