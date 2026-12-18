#!/usr/bin/env bash
# eBlockerOS 4.1 appliance import for Proxmox VE. Local release candidate.
set -Eeuo pipefail
export LC_ALL=C
umask 077
fail() { printf 'Error: %s\n' "$*" >&2; exit 1; }
kind=${1:-}
channel=${2:-}
shift 2 || fail "Specify vm|lxc and prod|stage|test"
case $kind in
  vm) cli=qm; content=images ;;
  lxc) cli=pct; content=rootdir ;;
  *) fail "Unknown guest type" ;;
esac
case $channel in
  prod)
    suffix=''
    keyhash=5f597f56bd5e98806fde1c1aeee99fe5411139cf90dc8940c185dedafc3f89a5
    cahash=ae25f851d95dd3529cb8884dd104b69ff8742944de921800000d0f93c1013e8f ;;
  stage)
    suffix=-stage
    keyhash=d490db64fa4a0b893c610f6214db154c26b2763818c654f91db6d1990ec60e86
    cahash=c6142bfe1b5934dbb4ed493a3fb0f521517a6fdd1ca185b5f506e6a712a62f39 ;;
  test) suffix=-test ;;
  *) fail 'Unknown environment' ;;
esac
[[ $# == 4 ]] || fail 'Expected plan|inspect|create IMAGE.img.xz NEW_ID STORAGE'
mode=$1 image=$2 id=$3 storage=$4
[[ $mode == plan || $mode == inspect || $mode == create ]] || fail 'Invalid action'
[[ $id =~ ^[1-9][0-9]{2,8}$ && $storage =~ ^[A-Za-z][A-Za-z0-9_.-]*$ ]] || fail 'Invalid ID or storage'
[[ -f $image ]] || fail 'Missing local image'
digest=9c691d258ab55d9d0f92bbb767c41e142d5a5d929fb57356e0b3bc760177d81d
verify() {
  local actual
  actual=$(sha256sum < "$1")
  [[ ${actual%% *} == "$2" ]] || fail "Checksum mismatch: $1"
}
verify "$image" "$digest"
echo "4.1.2 TEST image / $channel services / $kind $id / $storage / stopped / NIC disabled"
if [[ $mode == plan ]]; then exit 0; fi
[[ $EUID == 0 && $(uname -m) == x86_64 ]] || fail 'Requires root on amd64 PVE'
for cmd in pveversion pvesh pvesm "$cli" mount umount mountpoint curl xz tar; do
  command -v "$cmd" >/dev/null || fail "Missing $cmd"
done
free_id() {
  local next
  next=$(pvesh get /cluster/nextid --vmid "$id" --output-format json)
  [[ $next == "$id" || $next == "\"$id\"" ]] || fail 'ID unavailable'
}
pveversion
if [[ $mode == create ]]; then free_id; fi
pvesm status --content "$content" --storage "$storage" |
  awk -v s="$storage" '$1==s && $3=="active" && $6>=8388608 {ok=1} END{exit !ok}' || fail 'Check storage'
df -Pk /var/tmp | awk 'NR==2 && $4>=19922944 {ok=1} END{exit !ok}' || fail 'Need 19 GiB temporary space'
work=$(mktemp -d /var/tmp/eb41-XXXXXXXX)
root=$work/root
cleanup() {
  if mountpoint -q "$root"; then umount "$root" || return 1; fi
  rm -f -- "$work"/{disk.raw,rootfs.tar,input.xz,key,ca}
  rmdir "$root" "$work"
}
trap cleanup EXIT
mkdir "$root"
cp -- "$image" "$work/input.xz"
verify "$work/input.xz" "$digest"
base=https://raw.githubusercontent.com/eblocker/eblocker-bootstrap/ac7b0ffe9077c6e127bf7ed9554b17c2b4a6d0f3/src/main/setup/etc
key=eblocker$suffix.gpg
ca=eblocker$suffix-device-root.crt
if [[ $channel != test ]]; then
  curl -fsS --max-time 60 "$base/apt/trusted.gpg.d/$key" -o "$work/key"
  curl -fsS --max-time 60 "$base/ssl/certs/$ca" -o "$work/ca"
  verify "$work/key" "$keyhash"
  verify "$work/ca" "$cahash"
fi
xz -dc "$work/input.xz" > "$work/disk.raw"
[[ $(stat -c %s "$work/disk.raw") == 8589934592 ]] || fail 'Unexpected image size'
mount -t ext4 -o loop,offset=1048576,nosuid,nodev,noexec "$work/disk.raw" "$root"
apt=$root/etc/apt
conf=$root/opt/eblocker-icap/conf/configuration.properties
[[ ! -e $root/opt/eblocker-icap/keys/license.key ]] || fail 'Unexpected existing device'
if [[ $channel != test ]]; then
  domain=eblocker.org
  if [[ $channel == stage ]]; then domain=stage.eblocker.org; fi
  install -m644 "$work/key" "$apt/trusted.gpg.d/$key"
  install -m644 "$work/ca" "$root/etc/ssl/certs/$ca"
  sed -i -e "s/apt\.test\.eblocker\.org/apt.$domain/g" -e "s/eblocker-test-device-root.crt/$ca/g" \
    "$apt"/sources.list.d/{base-system,eblocker}.list "$apt/apt.conf.d/45apt-eblocker-com"
  sed -i -E '/^(registration\.truststore\.resource|baseurl\.(apt|api|my))[[:space:]]*=/d' "$conf"
  if [[ $channel == stage ]]; then
    printf '\nregistration.truststore.resource = classpath:stage-ca/eblocker-truststore.jks\n' >> "$conf"
    for service in apt api my; do printf 'baseurl.%s = https://%s.%s\n' "$service" "$service" "$domain" >> "$conf"; done
  fi
  rm -- "$apt/trusted.gpg.d/eblocker-dev.gpg" "$root/etc/ssl/certs/eblocker-test-device-root.crt"
  rm -f -- "$root"/var/lib/apt/lists/apt.test.eblocker.org_* "$root"/var/cache/apt/{pkgcache,srcpkgcache}.bin
  if grep -Fq 'test.eblocker.org' "$conf" "$apt"/sources.list.d/*.list "$apt/apt.conf.d/45apt-eblocker-com"; then fail 'Mixed channels'; fi
  grep -Fq "/etc/ssl/certs/$ca" "$apt/apt.conf.d/45apt-eblocker-com"
else
  domain=test.eblocker.org
fi
for repo in amd64 eblocker eblocker-lists; do
  grep -Fxq "deb https://apt.$domain/$repo bookworm main" "$apt"/sources.list.d/*.list
done
if [[ $kind == lxc ]]; then
  # Keep the vendor check in place. Override its path using the local ICAP configuration.
  helper=$root/opt/eblocker-icap/scripts/ipset-check-lxc
  [[ ! -e $helper && ! -L $helper ]] || fail 'Unexpected existing helper'
  cat > "$helper" <<'GUEST_SCRIPT'
#!/bin/bash
# Probe kernel functionality in a private network namespace, without modprobe.
set -euo pipefail
[[ $(systemd-detect-virt -c) == lxc ]]
for module in ip_set ip_set_hash_ipport xt_set; do
  [[ -d /sys/module/$module ]] || { echo "Missing host module $module" >&2; exit 1; }
done
exec unshare --net /bin/bash -eu <<'PROBE'
ip link set lo up
ipset restore <<'SETS'
create ebtest hash:ip,port family inet hashsize 0 maxelem 65536
create ebtmp hash:ip,port family inet hashsize 0 maxelem 65536
add ebtmp 192.0.2.1,tcp:443
swap ebtest ebtmp
destroy ebtmp
SETS
ipset -q test ebtest 192.0.2.1,tcp:443
if ipset -q test ebtest 192.0.2.1,tcp:80; then exit 1; fi
iptables -A OUTPUT -m set --match-set ebtest dst,dst -j RETURN
iptables -C OUTPUT -m set --match-set ebtest dst,dst -j RETURN
PROBE
GUEST_SCRIPT
  chmod 0755 "$helper"
  printf '\nnetwork.unix.ipset.checkSupport.command = ipset-check-lxc\n' >> "$conf"
  for module in ip_set ip_set_hash_ipport xt_set; do
    if [[ ! -d /sys/module/$module ]]; then
      echo "Warning: $module absent. Check IP set filtering before use." >&2
    fi
  done
  : > "$root/etc/fstab"
  # Reserve the SOCKS port for the vendor instance only.
  [[ $(readlink "$root/etc/tor/instances/eblocker/torrc") == /etc/tor/torrc-eblocker ]]
  test -L "$root/etc/systemd/system/multi-user.target.wants/tor@eblocker.service"
  ln -s /dev/null "$root/etc/systemd/system/tor@default.service"
  # Do not mount host debug/config filesystems inside a container.
  for unit in sys-kernel-config.mount sys-kernel-debug.mount; do
    dir=$root/etc/systemd/system/$unit.d
    install -d -m755 "$dir"
    printf '[Unit]\nConditionVirtualization=!container\n' > "$dir/eblocker-container.conf"
    chmod 644 "$dir/eblocker-container.conf"
  done
  tar --numeric-owner --acls --xattrs --one-file-system -C "$root" -cf "$work/rootfs.tar" .
fi
if [[ $mode == inspect ]]; then
  cat "$apt"/sources.list.d/*.list
  sha256sum "$apt"/trusted.gpg.d/eblocker*.gpg "$root"/etc/ssl/certs/eblocker*.crt
  exit 0
fi
umount "$root"
free_id
name=eb412-$kind-$channel
# pct creates traversal directories for UID-mapped tar with the caller's umask.
# The working directory remains private (0700).
umask 022
if [[ $kind == vm ]]; then
  qm create "$id" --name "$name" --ostype l26 --bios seabios --cores 4 --memory 4096 \
    --onboot 0 --boot order=sata0 --sata0 "$storage:0,import-from=$work/disk.raw"
else
  pct create "$id" "$work/rootfs.tar" --hostname "$name" --arch amd64 --ostype debian \
    --nameserver 127.0.0.1 --searchdomain localdomain \
    --unprivileged 1 --features nesting=1 --cores 4 --memory 4096 --rootfs "$storage:8" --onboot 0 --start 0
fi
cfg=$("$cli" config "$id")
[[ $("$cli" status "$id") == 'status: stopped' && $cfg == *"$storage:"* ]] || fail 'Inspect created guest'
if grep -Eq '^(net[0-9]+:|onboot: 1)' <<< "$cfg"; then fail 'Check isolation'; fi
if [[ $kind == lxc ]]; then
  grep -Fxq 'unprivileged: 1' <<< "$cfg"
  grep -Fxq 'features: nesting=1' <<< "$cfg"
  grep -Fxq 'nameserver: 127.0.0.1' <<< "$cfg"
  grep -Fq "rootfs: $storage:" <<< "$cfg"
else
  grep -Fq "sata0: $storage:" <<< "$cfg"
  grep -Fxq 'boot: order=sata0' <<< "$cfg"
fi
echo "Created $kind $id. Attach an isolated network before boot."
