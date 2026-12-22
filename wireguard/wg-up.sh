#!/bin/sh
# Bring up the WireGuard tunnel between the main site and Site B.
# Usage: wg-up.sh <this end: firewall|siteb>
set -e
KEYS=/wireguard
case "$1" in
  firewall) ADDR=10.99.0.1/30; PEER=siteb;    ENDPOINT=192.0.2.20:51820; ALLOWED=10.99.0.2/32,10.30.10.0/24; ROUTE=10.30.10.0/24 ;;
  siteb)    ADDR=10.99.0.2/30; PEER=firewall; ENDPOINT=192.0.2.10:51820; ALLOWED=10.99.0.1/32,10.10.0.0/16; ROUTE=10.10.0.0/16 ;;
  *) echo "Usage: $0 firewall|siteb" >&2; exit 1 ;;
esac
ip link add wg0 type wireguard || { echo "Kernel WireGuard not available" >&2; exit 1; }
wg set wg0 listen-port 51820 private-key "$KEYS/$1.key" \
  peer "$(cat "$KEYS/$PEER.pub")" endpoint "$ENDPOINT" allowed-ips "$ALLOWED" persistent-keepalive 25
ip addr add "$ADDR" dev wg0
ip link set wg0 up
ip route replace "$ROUTE" dev wg0
echo "WireGuard up on $1"
