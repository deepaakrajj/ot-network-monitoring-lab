"""DMZ historian: reads the PLC, serves the latest values to IT over HTTP."""
import json
import os
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pymodbus.client import ModbusTcpClient

PLC = os.environ.get("PLC_IP", "10.10.20.10")
latest = {"status": "no data yet"}


def poll():
    global latest
    while True:
        client = ModbusTcpClient(PLC, port=502, timeout=3)
        try:
            if not client.connect():
                raise ConnectionError("PLC not reachable")
            reply = client.read_holding_registers(address=0, count=3, slave=1)
            if reply.isError():
                raise RuntimeError(str(reply))
            level, rpm, setpoint = reply.registers
            latest = {"status": "ok", "level": level, "pump_rpm": rpm,
                      "setpoint": setpoint, "read_at": int(time.time())}
        except Exception as err:
            latest = {"status": "error", "detail": str(err)}
        finally:
            client.close()
        time.sleep(5)


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        body = json.dumps(latest).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


threading.Thread(target=poll, daemon=True).start()
print("Historian listening on port 8080", flush=True)
ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
