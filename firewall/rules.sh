#!/bin/sh
# Default deny between zones. Only the DMZ historian path is allowed.
# Rules match IP addresses, because eth0/eth1/eth2 order changes on rebuild.
set -e
IT=10.10.40.0/24
OT=10.10.20.0/24
WORKSTATION=10.10.40.10
HISTORIAN=10.10.35.10
PLC=10.10.20.10

iptables -P INPUT DROP
iptables -P FORWARD DROP
iptables -F INPUT
iptables -F FORWARD

iptables -A INPUT -i lo -j ACCEPT
iptables -A INPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT

iptables -A FORWARD -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
iptables -A FORWARD -s "$IT" -d "$OT" -j DROP
iptables -A FORWARD -p tcp -s "$WORKSTATION" -d "$HISTORIAN" --dport 8080 -j ACCEPT
iptables -A FORWARD -p tcp -s "$HISTORIAN" -d "$PLC" --dport 502 -j ACCEPT
echo "Firewall rules loaded"
