"""Simulated PLC: a water tank with a pump, served over Modbus TCP."""
import asyncio
from pymodbus.datastore import (ModbusSequentialDataBlock, ModbusServerContext,
                                ModbusSlaveContext)
from pymodbus.server import StartAsyncTcpServer

HOLDING = 3  # function code 3 = holding registers
LEVEL, PUMP_RPM, SETPOINT = 0, 1, 2

store = ModbusSlaveContext(hr=ModbusSequentialDataBlock(0, [0] * 20))
store.setValues(HOLDING, LEVEL, [40, 0, 50])


async def process():
    """Move tank level toward the setpoint, one percent per second."""
    while True:
        level, _, setpoint = store.getValues(HOLDING, LEVEL, 3)
        if level < setpoint:
            level, rpm = level + 1, 1200
        elif level > setpoint:
            level, rpm = level - 1, 0
        else:
            rpm = 600
        store.setValues(HOLDING, LEVEL, [level, rpm])
        await asyncio.sleep(1)


async def main():
    task = asyncio.create_task(process())
    print("PLC listening on port 502", flush=True)
    await StartAsyncTcpServer(
        ModbusServerContext(slaves=store, single=True), address=("0.0.0.0", 502))
    task.cancel()


asyncio.run(main())
