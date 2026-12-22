"""Simulated HMI: reads the PLC every 2 seconds and prints the values."""
import os
import time
from pymodbus.client import ModbusTcpClient

PLC = os.environ.get("PLC_IP", "10.10.20.10")

while True:
    client = ModbusTcpClient(PLC, port=502, timeout=3)
    try:
        if not client.connect():
            print("PLC not reachable", flush=True)
        else:
            reply = client.read_holding_registers(address=0, count=3, slave=1)
            if reply.isError():
                print(f"Modbus error: {reply}", flush=True)
            else:
                level, rpm, setpoint = reply.registers
                print(f"level={level}% pump={rpm}rpm setpoint={setpoint}%", flush=True)
    except Exception as err:
        print(f"Poll failed: {err}", flush=True)
    finally:
        client.close()
    time.sleep(2)
