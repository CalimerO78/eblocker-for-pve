# VM and LXC on Proxmox® VE

[Overview](../../README.md) · [Operations](operations.md)

## 1. Prepare the host

Use a disposable amd64 PVE 9 node with four available cores and 4 GiB RAM per guest. Reserve 19 GiB free in `/var/tmp` plus 8 GiB per guest and extra headroom. The selected storage must support `images` for VM or `rootdir` for LXC. You need standard PVE utilities, ext4 loop mounts, curl, xz, GNU tar and HTTPS access to GitHub for the pinned prod/stage bootstrap files.

Download the [original VM disk](https://eblocker.org/official-downloads/eBlockerVM-4.1.2-amd64-test.img.xz) for **both** variants. Work from the package root in a trusted directory. Use a fresh ID from your cluster and an active storage name. Replace all examples before proceeding.

```bash
pvesh get /cluster/nextid
pvesm status
df -h /var/tmp
image=/mnt/input/eBlockerVM-4.1.2-amd64-test.img.xz
store=local-lvm
kind=vm
id=990
```

**LXC only** — set `kind=lxc` and choose another free ID. Nesting exposes more host kernel interfaces. Confirm that your host policy allows it. Check modules after every host reboot. If any check fails, use a VM or consult the host administrator. No TUN device is passed through.

```bash
for m in ip_set ip_set_hash_ipport xt_set; do
  test -d "/sys/module/$m" || echo "Missing: $m"
done
```

## 2. Review one step at a time

`plan` checks arguments and the full image hash. It cannot reserve an ID or check available storage.

```bash
bash pve41/eblocker-pve.sh "$kind" prod plan "$image" "$id" "$store"
```

Run the following steps as root in the same shell with the variables set. `inspect` prepares and mounts a temporary copy. Check the Bookworm sources for amd64, eblocker and eblocker-lists at apt.eblocker.org. Stop on any error or unexpected channel.

```bash
bash pve41/eblocker-pve.sh "$kind" prod inspect "$image" "$id" "$store"
```

Only `create` writes a new guest. Check the ID again. A failure can leave a partial guest or disk. Inspect the task log before retrying.

```bash
bash pve41/eblocker-pve.sh "$kind" prod create "$image" "$id" "$store"
```

## 3. First boot

In PVE confirm the guest is stopped, autostart is off and no NIC exists. VM uses SeaBIOS and SATA0. LXC must show unprivileged mode, nesting and DNS 127.0.0.1. The container uses its own IP-set probe, skips debugfs/configfs and reserves the Tor listener for eBlocker.

Create a private bridge without physical ports, forwarding or uplink. Connect only a lab DHCP server, a test client and one appliance. Attach one E1000 NIC to the VM or eth0 with DHCP to the CT. Start manually. Find the address in the DHCP leases and follow [the checks](operations.md).
