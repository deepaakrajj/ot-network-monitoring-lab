FROM python:3.12-slim
RUN pip install --no-cache-dir pymodbus==3.8.6
WORKDIR /app
COPY plc.py hmi.py ./
