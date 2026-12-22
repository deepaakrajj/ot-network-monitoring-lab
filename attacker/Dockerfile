FROM python:3.12-slim
RUN apt-get update && apt-get install -y --no-install-recommends iproute2 nmap \
    && rm -rf /var/lib/apt/lists/* \
    && pip install --no-cache-dir pymodbus==3.8.6
CMD ["sleep", "infinity"]
