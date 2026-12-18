# VM und LXC auf Proxmox® VE

[Übersicht](../../README.de.md) · [Betrieb](operations.md)

## 1. Host vorbereiten

Nutze einen entbehrlichen amd64-Testhost mit PVE 9, vier verfügbaren Kernen und 4 GiB RAM je Gast. Halte 19 GiB in `/var/tmp` sowie 8 GiB je Gast und Reserve frei. Der Speicher muss für VMs `images` oder für LXC `rootdir` unterstützen. Benötigt werden die PVE-Werkzeuge, ext4-Loop-Mounts, curl, xz, GNU tar und für prod/stage HTTPS-Zugriff auf die festgelegten Bootstrap-Dateien bei GitHub.

Lade für **beide** Varianten das [Original-VM-Abbild](https://eblocker.org/official-downloads/eBlockerVM-4.1.2-amd64-test.img.xz) herunter. Arbeite im Paketstamm in einem vertrauenswürdigen Verzeichnis. Wähle eine freie ID im Cluster und einen aktiven Speicher. Passe die Beispiele vor der Ausführung an.

```bash
pvesh get /cluster/nextid
pvesm status
df -h /var/tmp
image=/mnt/input/eBlockerVM-4.1.2-amd64-test.img.xz
store=local-lvm
kind=vm
id=990
```

**Nur LXC** — setze `kind=lxc` und wähle eine andere freie ID. Nesting macht zusätzliche Schnittstellen des Hostkernels zugänglich. Prüfe, ob das erlaubt ist. Kontrolliere die Module nach jedem Host-Neustart. Fehlt eines, nutze eine VM oder kläre die Konfiguration mit der Administration. TUN wird nicht durchgereicht.

```bash
for m in ip_set ip_set_hash_ipport xt_set; do
  test -d "/sys/module/$m" || echo "Missing: $m"
done
```

## 2. Schritte einzeln prüfen

`plan` prüft Argumente und den Hash des gesamten Abbilds. Der Schritt reserviert keine ID und prüft keinen Speicherplatz.

```bash
bash pve41/eblocker-pve.sh "$kind" prod plan "$image" "$id" "$store"
```

Führe die folgenden Schritte als root in derselben Shell mit gesetzten Variablen aus. `inspect` bereitet eine temporäre Kopie vor und hängt sie ein. Kontrolliere die Bookworm-Quellen für amd64, eblocker und eblocker-lists auf apt.eblocker.org. Brich bei Fehlern oder einem unerwarteten Kanal ab.

```bash
bash pve41/eblocker-pve.sh "$kind" prod inspect "$image" "$id" "$store"
```

Erst `create` legt einen Gast an. Prüfe die ID erneut. Nach einem Fehler können Teile eines Gasts oder eine Platte zurückbleiben. Prüfe vor einem neuen Versuch das Aufgabenprotokoll.

```bash
bash pve41/eblocker-pve.sh "$kind" prod create "$image" "$id" "$store"
```

## 3. Erster Start

Prüfe in PVE, dass der Gast gestoppt ist, Autostart aus ist und keine Netzwerkkarte existiert. Die VM verwendet SeaBIOS und SATA0. Beim LXC müssen unprivilegierter Betrieb, Nesting und DNS 127.0.0.1 gesetzt sein. Der Container verwendet einen eigenen IP-Set-Test, überspringt debugfs/configfs und reserviert den Tor-Port für eBlocker.

Erstelle eine private Bridge ohne physische Ports, Weiterleitung oder Uplink. Schließe nur einen Labor-DHCP-Server, einen Testclient und eine Appliance an. Füge bei der VM eine E1000-Karte oder beim CT eth0 mit DHCP hinzu. Starte manuell. Ermittle die Adresse im DHCP-Lease und folge den [Prüfschritten](operations.md).
