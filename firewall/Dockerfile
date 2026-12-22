FROM alpine:3.20
RUN apk add --no-cache iproute2 iptables tcpdump
COPY rules.sh /rules.sh
CMD ["sh", "-c", "sh /rules.sh && exec sleep infinity"]
