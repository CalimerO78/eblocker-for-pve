# Community-Installer für eBlockerOS auf Proxmox® VE · RC3

[English](README.md) · **Deutsch**

Unabhängiger Entwurf für Proxmox VE 9 auf amd64. Die Starter verwenden eBlockerOS 4.1.2 TEST mit PROD-Dienstadressen. Die Gäste bleiben ohne Netzwerkkarte gestoppt. Erst nach Prüfung an eine isolierte Test-Bridge anschließen. Keine offizielle Aufnahme in Community Scripts.

[VM und LXC installieren](docs/de/proxmox.md) · [Prüfung und Wiederherstellung](docs/de/operations.md) · [Sicherheit](SECURITY.de.md)

## Lokal prüfen

Im entpackten Verzeichnis als normaler Benutzer ausführen. Für die beiden letzten Befehle das unveränderte Herstellerabbild und passende IDs und Speichernamen einsetzen. Der lokale Importer ist für diesen Entwurf erforderlich.

```bash
sha256sum -c SHA256SUMS
bash tests/offline.sh
export EBLOCKER_IMPORTER="$PWD/pve41/eblocker-pve.sh"
image=/mnt/input/eBlockerVM-4.1.2-amd64-test.img.xz
bash vm/eblocker-vm.sh plan "$image" 990 local-lvm
bash tools/pve/eblocker-lxc.sh plan "$image" 991 local-lvm
```

## Interaktive Installation

Im geprüften Paketverzeichnis als root **einen** Starter aufrufen. Freie ID und Zielspeicher eingeben. Nur die exakte Eingabe `CREATE` startet den Download des Herstellerabbilds und die Erstellung. Jede andere Bestätigung bricht ab. Die Starter prüfen den lokalen Importer per SHA-256. Für LXC zuerst die Hinweise zu Nesting und Kernelmodulen lesen.

~~~bash
unset EBLOCKER_IMPORTER
bash vm/eblocker-vm.sh
# OR
bash tools/pve/eblocker-lxc.sh
~~~

[EUPL-1.2](LICENSE) · [Notices / Hinweise](NOTICE.md)
