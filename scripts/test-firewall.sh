#!/usr/bin/env bash
# Try one TCP connection on each path and report whether it opens.
check() {  # container, destination, port, description
  docker exec "$1" python -c "
import socket
try:
    socket.create_connection(('$2', $3), 3).close()
    print('OPEN     $4')
except OSError as err:
    print('BLOCKED  $4 (%s)' % err)"
}
echo "Tested: $(date '+%F %T %Z')"
check it-workstation 10.10.20.10 502  "IT workstation -> PLC :502"
check it-workstation 10.10.35.10 8080 "IT workstation -> DMZ historian :8080"
check historian      10.10.20.10 502  "DMZ historian -> PLC :502"
check hmi            10.10.20.10 502  "HMI -> PLC :502 (same OT network)"
