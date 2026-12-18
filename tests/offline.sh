#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
bash pve41/test-offline.sh
tmp=$(mktemp -d)
trap 'rm -f -- "$tmp/bad" "$tmp/msg"; rmdir "$tmp"' EXIT
echo bad > "$tmp/bad"
for f in vm/eblocker-vm.sh tools/pve/eblocker-lxc.sh; do
  bash -n "$f"
  if EBLOCKER_IMPORTER="$tmp/bad" bash "$f" plan "$tmp/bad" 990 local-lvm >"$tmp/msg" 2>&1; then exit 1; fi
  grep -q 'Unexpected SHA-256' "$tmp/msg"
  if EBLOCKER_IMPORTER="$PWD/pve41/eblocker-pve.sh" bash "$f" plan "$tmp/bad" 990 local-lvm >"$tmp/msg" 2>&1; then exit 1; fi
  grep -q 'Checksum mismatch' "$tmp/msg"
done
echo 'Both launcher checks passed'
