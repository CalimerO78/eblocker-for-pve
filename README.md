# Community installers for eBlockerOS on Proxmox® VE · RC3

**English** · [Deutsch](README.de.md)

Independent candidate for Proxmox VE 9 on amd64. Both launchers use eBlockerOS 4.1.2 TEST with production service endpoints. Guests remain stopped without network adapters. Inspect before connecting to an isolated test bridge. No official Community Scripts inclusion.

[Install VM and LXC](docs/en/proxmox.md) · [Checks and recovery](docs/en/operations.md) · [Security](SECURITY.md)

## Local review

Run as a regular user from the extracted directory. For the last two commands supply the original vendor image, appropriate IDs and storage names. This draft requires the local importer.

```bash
sha256sum -c SHA256SUMS
bash tests/offline.sh
export EBLOCKER_IMPORTER="$PWD/pve41/eblocker-pve.sh"
image=/mnt/input/eBlockerVM-4.1.2-amd64-test.img.xz
bash vm/eblocker-vm.sh plan "$image" 990 local-lvm
bash tools/pve/eblocker-lxc.sh plan "$image" 991 local-lvm
```

## Interactive installation

Run **one** launcher as root from the verified package directory. Enter a free ID and target storage. Only the exact confirmation `CREATE` starts the vendor image download and guest creation. Any other confirmation cancels. Both launchers verify the local importer using SHA-256. For LXC, read the nesting and kernel module requirements first.

~~~bash
unset EBLOCKER_IMPORTER
bash vm/eblocker-vm.sh
# OR
bash tools/pve/eblocker-lxc.sh
~~~

[EUPL-1.2](LICENSE) · [Notices / Hinweise](NOTICE.md)
