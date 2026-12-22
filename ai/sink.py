# Test receiver: accepts connections on 8443 and throws the data away.
import socket
s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind(("0.0.0.0", 8443)); s.listen()
while True:
    c, _ = s.accept()
    while c.recv(65536): pass
    c.close()
