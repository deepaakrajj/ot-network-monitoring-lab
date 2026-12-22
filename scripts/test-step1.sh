#!/usr/bin/env bash
IMG=ot-lab-firewall
echo "=== 1. Firewall to internet (want FAIL) ==="
docker exec firewall ping -c 2 -W 2 1.1.1.1
echo "=== 2. IT device to internet, default route (want FAIL) ==="
docker run --rm --network it_net "$IMG" ping -c 2 -W 2 1.1.1.1
echo "=== 3. IT device to internet via firewall (want FAIL) ==="
docker run --rm --network it_net --cap-add NET_ADMIN "$IMG" \
  sh -c "ip route replace default via 10.10.40.254; ping -c 2 -W 2 1.1.1.1"
echo "=== 4. IT to OT via firewall (want WORK) ==="
docker run -d --rm --name t-ot --network ot_net --ip 10.10.20.50 --cap-add NET_ADMIN "$IMG" \
  sh -c "ip route replace 10.10.40.0/24 via 10.10.20.254; sleep 300" >/dev/null
docker run --rm --network it_net --ip 10.10.40.50 --cap-add NET_ADMIN "$IMG" \
  sh -c "ip route replace 10.10.20.0/24 via 10.10.40.254; ping -c 3 -W 2 10.10.20.50"
docker rm -f t-ot >/dev/null
echo "=== 5. Firewall interfaces ==="
docker exec firewall ip -br addr
