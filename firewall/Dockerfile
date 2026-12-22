FROM alpine:3.20
RUN apk add --no-cache iproute2 iptables nftables tcpdump wireguard-tools bash coreutils
COPY rules.nft /rules.nft
CMD ["sh", "-c", "nft -f /rules.nft || exit 1; echo 'Firewall rules loaded'; sh /wireguard/wg-up.sh firewall || echo 'WireGuard failed'; exec sleep infinity"]
