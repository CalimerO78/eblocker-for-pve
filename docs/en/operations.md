# Checks and recovery

[Overview](../../README.md) · [VM / LXC](proxmox.md)

## Acceptance

On the isolated PVE test client replace the example address with the lease. A brief 503 during startup is possible. Expect three 200 responses. Do not enter credentials or activate a device.

```bash
guest=192.0.2.10
for path in settings/ dashboard/ registration; do
  curl --noproxy '*' -m 15 -sS -o /dev/null -w '%{http_code}\n' "http://$guest/$path"
done
```

In the LXC console check for failed units, PONG, populated malware sets and matching firewall rules.

```bash
systemctl --failed
redis-cli ping
ipset list -t
iptables-save | grep match-set
```

| Symptom | Action |
|---|---|
| Checksum mismatch | Stop. Confirm the exact original file and version. Never replace the pin to bypass the check. |
| No IP or persistent 503 | Check the isolated bridge, DHCP lease, memory and service logs. Keep the uplink disconnected. |
| Empty sets | Inspect kernel modules and service logs. Prefer VM if the CT lacks features. |

## Upgrade and rollback

1. Stop the appliance cleanly. Back up the entire stopped guest including every data disk to protected storage. Check mount exclusions, external volumes and bind mounts separately.
2. Restore to a new ID with autostart off and no network. Verify attached disks before boot. Keep the original stopped. Attach only the isolated bridge for PVE tests. Repeat the checks above and compare settings. Record the result privately.
3. Build the new version separately. Never copy registrations between channels. Recheck package sources and bootstrap settings after changes. On failure stop and disconnect the new guest, then restart the preserved original in isolation. Remove only verified disposable resources after checking ownership and backups.

## Coverage

PVE 9.3.1 on amd64. The importer was tested with an isolated DHCP network, HTTP access and restore to new IDs for both VM and unprivileged LXC. Public release downloads and interactive prompts await testing.
