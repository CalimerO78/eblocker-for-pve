#!/usr/bin/env bash
# Run as root inside a disposable unprivileged Debian LXC with a TUN device.
set -euo pipefail
[[ $(systemd-detect-virt -c) == lxc && -c /dev/net/tun ]]
if [[ ${1:-} != isolated ]]; then exec unshare -n bash "$0" isolated; fi
[[ $(ls /sys/class/net 2>/dev/null) == lo || -z $(ip route) ]]
umask 077
tmp=$(mktemp -d /run/eb-vpn-XXXXXXXX)
cd "$tmp"
cleanup() {
  for pid in ${client:-} ${server:-} ${peer:-}; do kill "$pid" 2>/dev/null || true; done
  wait || true
  rm -f -- ./*.key ./*.csr ./*.crt ./*.ext ./*.log
  rmdir "$tmp"
}
trap cleanup EXIT
unshare -n sleep 90 &
peer=$!
sleep 1
[[ $(readlink /proc/self/ns/net) != "$(readlink /proc/$peer/ns/net)" ]]
remote() { nsenter -t "$peer" -n -- "$@"; }
ip link add vpna type veth peer name vpnb netns "$peer"
ip addr add 192.0.2.1/30 dev vpna
ip link set vpna up
ip link set lo up
remote ip link set lo up
remote ip addr add 192.0.2.2/30 dev vpnb
remote ip link set vpnb up
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes -days 1 \
  -subj /CN=isolated-test -keyout ca.key -out ca.crt 2>ca.log
for role in client server; do
  openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
    -keyout "$role.key" -out "$role.csr" -subj "/CN=$role" 2>request.log
  printf 'keyUsage=digitalSignature,keyEncipherment\nextendedKeyUsage=%sAuth\n' "$role" > "$role.ext"
  openssl x509 -req -in "$role.csr" -CA ca.crt -CAkey ca.key -days 1 \
    -extfile "$role.ext" -out "$role.crt" 2>sign.log
done
args=(--dev tun41 --proto udp --port 1194 --ca ca.crt --disable-dco --tls-version-min 1.2
  --data-ciphers AES-256-GCM --data-ciphers-fallback AES-256-GCM --verb 3)
openvpn "${args[@]}" --tls-server --dh none --cert server.crt --key server.key \
  --remote-cert-tls client --ifconfig 198.51.100.1 198.51.100.2 >server.log 2>&1 &
server=$!
nsenter -t "$peer" -n -- openvpn "${args[@]}" --tls-client --remote 192.0.2.1 \
  --cert client.crt --key client.key --remote-cert-tls server \
  --ifconfig 198.51.100.2 198.51.100.1 >client.log 2>&1 &
client=$!
for attempt in {1..20}; do
  if grep -q 'Initialization Sequence Completed' client.log && grep -q 'Initialization Sequence Completed' server.log; then break; fi
  sleep 1
done
for log in server.log client.log; do
  grep -q 'Initialization Sequence Completed' "$log" || { tail -12 "$log"; exit 1; }
  grep -E 'Control Channel:|Data Channel:|Initialization Sequence Completed' "$log"
done
ping -I tun41 -c 3 -W 2 198.51.100.2
remote ping -I tun41 -c 3 -W 2 198.51.100.1
