# Prüfung und Wiederherstellung

[Übersicht](../../README.de.md) · [VM / LXC](proxmox.md)

## Abnahme

Ersetze auf dem isolierten PVE-Testclient die Beispieladresse durch die zugewiesene IP. Beim Start ist kurzzeitig 503 möglich. Erwarte dreimal 200. Gib keine Zugangsdaten ein und aktiviere kein Gerät.

```bash
guest=192.0.2.10
for path in settings/ dashboard/ registration; do
  curl --noproxy '*' -m 15 -sS -o /dev/null -w '%{http_code}\n' "http://$guest/$path"
done
```

Prüfe in der LXC-Konsole fehlgeschlagene Dienste, PONG, gefüllte Malware-Sets und passende Firewallregeln.

```bash
systemctl --failed
redis-cli ping
ipset list -t
iptables-save | grep match-set
```

| Symptom | Maßnahme |
|---|---|
| Prüfsummenfehler | Stoppen. Originaldatei und Version kontrollieren. Den Sollwert niemals zur Umgehung ändern. |
| Keine IP oder dauerhaft 503 | Isolierte Bridge, DHCP-Lease, RAM und Dienstprotokolle prüfen. Uplink getrennt lassen. |
| Leere Sets | Kernelmodule und Dienstprotokolle prüfen. Bei fehlenden CT-Funktionen die VM nutzen. |

## Update und Rückkehr

1. Fahre die Appliance sauber herunter. Sichere den gestoppten Gast samt allen Datenplatten geschützt. Prüfe ausgeschlossene Mounts, externe Volumes und Bind-Mounts separat.
2. Stelle unter neuer ID ohne Autostart und Netzwerk wieder her. Prüfe die Platten vor dem Start. Lasse das Original gestoppt. Verbinde für PVE-Tests nur die isolierte Bridge. Wiederhole die Prüfungen und vergleiche die Einstellungen. Halte das Ergebnis privat fest.
3. Baue die neue Version separat auf. Übertrage keine Registrierungen zwischen Kanälen. Kontrolliere nach Änderungen Paketquellen und Bootstrap-Einstellungen. Bei Fehlern den neuen Gast stoppen und trennen, dann das erhaltene Original isoliert starten. Entferne nur eindeutig zugeordnete Testressourcen nach Prüfung von Eigentum und Sicherung.

## Testumfang

PVE 9.3.1 auf amd64. Der Importer wurde für VM und unprivilegierten LXC mit isoliertem DHCP, Webzugriff und Wiederherstellung unter neuer ID geprüft. Der öffentliche Release-Download und die interaktiven Dialoge sind noch offen.
