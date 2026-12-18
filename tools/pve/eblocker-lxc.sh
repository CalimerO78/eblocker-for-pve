#!/usr/bin/env bash
# eBlockerOS 4.1.2 appliance • https://github.com/eblocker/eblocker
set -euo pipefail
umask 077
kind=lxc
digest=f89f05f0e8b57ffdf313fff28bdbb421448387b761bb70e5246181dc83f516c1
tmpdir=$(mktemp -d /var/tmp/ebloader-XXXXXXXX)
clean_launcher() {
  rm -f -- "$tmpdir"/{import.sh,appliance.xz}
  rmdir "$tmpdir"
}
trap clean_launcher EXIT
verify_launcher_file() {
  local actual
  actual=$(sha256sum < "$1")
  [[ ${actual%% *} == "$2" ]] || { echo "Unexpected SHA-256 for $1" >&2; exit 1; }
}
here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
cp -- "${EBLOCKER_IMPORTER:-$here/../../pve41/eblocker-pve.sh}" "$tmpdir/import.sh"
verify_launcher_file "$tmpdir/import.sh" "$digest"
if [[ $# == 0 ]]; then
  echo "eBlockerOS 4.1.2 test build with production services. No automatic registration."
  echo "The guest will be stopped without a NIC. Use an isolated test network."
  echo "Unprivileged CT with nesting. Host IP set support required. TUN is not assigned."
  read -rp "New container ID: " new_id </dev/tty
  read -rp "Target storage: " pool </dev/tty
  [[ $new_id =~ ^[1-9][0-9]{2,8}$ && $pool =~ ^[A-Za-z][A-Za-z0-9_.-]*$ ]] || exit 2
  [[ $EUID == 0 && $(uname -m) == x86_64 ]] && command -v pveversion >/dev/null || { echo "Requires root on amd64 PVE" >&2; exit 1; }
  read -rp "Download 600 MB and create $kind $new_id on $pool? Type CREATE: " consent </dev/tty
  [[ $consent == CREATE ]] || { echo "Cancelled"; exit 0; }
  curl -fsS --max-time 1800 --max-filesize 600353504 \
    https://eblocker.org/official-downloads/eBlockerVM-4.1.2-amd64-test.img.xz -o "$tmpdir/appliance.xz"
  set -- create "$tmpdir/appliance.xz" "$new_id" "$pool"
fi
bash "$tmpdir/import.sh" "$kind" prod "$@"
