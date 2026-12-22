FROM alpine:3.20
RUN apk add --no-cache iproute2 iptables nftables tcpdump
COPY rules.nft /rules.nft
CMD ["sh", "-c", "nft -f /rules.nft && echo 'Firewall rules loaded' && exec sleep infinity"]
