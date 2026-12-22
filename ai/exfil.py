# Test sender: every N seconds, send 4 KB of random bytes to <dest>:8443.
# Usage: python exfil.py <dest> <seconds> <every>
import os, socket, sys, time
dest, seconds, every = sys.argv[1], float(sys.argv[2]), float(sys.argv[3])
end = time.time() + seconds
while time.time() < end:
    try:
        c = socket.create_connection((dest, 8443), 3); c.sendall(os.urandom(4096)); c.close()
    except OSError: pass
    time.sleep(every)
