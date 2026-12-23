#!/usr/bin/env bash
# Prove the Site B tunnel: routes, encryption on the WAN, Zeek visibility, and blocked reverse path.
cd "$(dirname "$0")/.." || exit 1
OUT=docs/evidence/04b-siteb.txt
can_connect() {  # container, address, port
  docker exec "$1" python -c "
import socket
try:
    socket.create_connection(('$2', $3), 3).close(); print('OPEN')
except OSError as err:
    print('BLOCKED (%s)' % err)"
}
{
  echo "Site B test, $(date '+%F %T %Z')"
  echo; echo "[1] WireGuard status on main firewall"
  docker exec firewall wg show wg0 | grep -E 'endpoint|allowed ips|latest handshake|transfer'

  echo; echo "[2] Route tables"
  echo "-- hmi-siteb";   docker exec hmi-siteb ip route
  echo "-- firewall";    docker exec firewall ip route
  echo "-- siteb-router"; docker exec siteb-router ip route
  echo "-- siteb-plc";   docker exec siteb-plc ip route

  echo; echo "[3] HMI-B reading Site B PLC"
  docker logs --tail 3 hmi-siteb

  echo; echo "[4] What the WAN link sees (6 packets)"
  docker run --rm --network host --cap-add NET_ADMIN --cap-add NET_RAW ot-lab-firewall \
    timeout 20 tcpdump -ni br-wan -c 6 2>/dev/null

  echo; echo "[5] Zeek OT sensor, Site B traffic (waiting 70 s for finished connections)"
  sleep 70
  docker exec zeek-ot sh -c "zeek-cut id.orig_h id.resp_h id.resp_p service conn_state < conn.log" | grep 10.30.10.10 | sort | uniq -c
  echo "-- Modbus"
  docker exec zeek-ot sh -c "zeek-cut id.orig_h id.resp_h func pdu_type < modbus.log" | grep 10.30.10.10 | sort | uniq -c

  echo; echo "[6] Reverse path, Site B PLC to main PLC (want BLOCKED)"
  can_connect siteb-plc 10.10.20.10 502

  echo; echo "[7] Firewall counters for tunnel rules"
  docker exec firewall nft list chain inet lab forward | grep -E '10.30.10.10'
  docker exec siteb-router nft list chain inet siteb forward | grep counter
} | tee "$OUT"
