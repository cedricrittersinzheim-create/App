# Drei Reiche · Werkstatt

Privater Entwicklungsstand des Aufbauspiels für Godot 4.8. Die Vorschau 1.3.1 ist der letzte hier enthaltene macOS-Build. Der Quellstand enthält zusätzlich die Untersuchung der Berufsmodelle. Die nächsten Ausbauschritte sind im [Werkstattbericht](Drei-Reiche-Werkstatt/docs/WERKSTATT_131.md) aufgeführt.

## Start auf dem Mac

1. Das Repository vollständig klonen.
2. Im Hauptordner `./Wiederherstellen.command` ausführen. Das Skript setzt Modelle und beide Installationsdateien aus den Teilen zusammen und prüft SHA-256. Es überschreibt keine abweichenden vorhandenen Dateien.
3. Zum Probespielen das DMG im Ordner Werkstatt-Vorschau-131 öffnen oder mit Godot 4.8 die Datei „Drei Reiche Werkstatt Probespiel.command“ starten.

Die App ist lokal signiert. Eine Apple-Notarisierung liegt nicht vor. Das PKG kann eine vorhandene Installation aktualisieren.

## Projekt

- [Handbuch](Drei-Reiche-Werkstatt/docs/HANDBUCH.md)
- [Prüfbericht](Drei-Reiche-Werkstatt/AUDIT.md)
- [Testübersicht](Drei-Reiche-Werkstatt/abnahme/final131.txt)
- [Screenshots](Drei-Reiche-Werkstatt/abnahme/)

Die Quelldateien liegen unter Drei-Reiche-Werkstatt. Für die automatisierten Tests im Projektordner GODOT auf das lokale Godot-Programm setzen und `zsh tools/check.sh test_card test_mass` ausführen. Die macOS-Paketierung benötigt zusätzlich die lokale Basis-App. Persönliche Spielstände, lokale Protokolle und der Godot-Importcache sind ausgeschlossen.
