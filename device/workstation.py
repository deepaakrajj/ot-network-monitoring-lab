"""IT workstation: reads plant data from the DMZ historian, never from the PLC."""
import os
import time
import urllib.request

URL = os.environ.get("HISTORIAN_URL", "http://10.10.35.10:8080/")

while True:
    try:
        with urllib.request.urlopen(URL, timeout=3) as reply:
            print(reply.read().decode(), flush=True)
    except Exception as err:
        print(f"Historian request failed: {err}", flush=True)
    time.sleep(10)
