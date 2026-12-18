#!/usr/bin/env bash
# No network or guest changes. Run with an ordinary Linux user.
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
app=$here/eblocker-pve.sh
bash -n "$app"
bash -n "$here/openvpn-smoke.sh"
tmp=$(mktemp -d)
trap 'rm -f -- "$tmp/bad" "$tmp/msg"; rmdir "$tmp"' EXIT
printf 'intentionally invalid fixture\n' > "$tmp/bad"
reject() {
  local error=$1
  shift
  if bash "$app" "$@" > "$tmp/msg" 2>&1; then
    echo "Expected rejection: $*" >&2
    exit 1
  fi
  grep -Fq "$error" "$tmp/msg"
}
reject 'Unknown environment' vm beta plan "$tmp/bad" 990 local-lvm
reject 'Invalid ID' vm prod plan "$tmp/bad" 0 local-lvm
reject 'Invalid ID' lxc prod plan "$tmp/bad" 991 'bad,name'
reject 'Invalid action' vm prod destroy "$tmp/bad" 990 local-lvm
for kind in vm lxc; do
  for channel in prod test stage; do
    reject 'Checksum mismatch' "$kind" "$channel" plan "$tmp/bad" 990 local-lvm
  done
done
echo 'Syntax and rejection checks passed.'
