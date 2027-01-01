# Drei Reiche · M9

Starte das Spiel über „Drei Reiche M9 starten.command“ im übergeordneten Ordner. Der Starter verwendet Godot 4.8 aus der M2-Installation. Die Kopie hat einen eigenen Speicherordner unter ~/Library/Application Support/Drei-Reiche-M9. Der interne Projektname und das Datenformat 58 bleiben kompatibel mit den M8-Tests. Der Fenstertitel kennzeichnet M9.

## Änderungen

- worker.gd fasst die Körperteile einfacher Träger in der Fernansicht zu einem Mesh mit Vertexfarben zusammen. Pro Kultur und Hemdfarbe entstehen bei Bedarf zwölf Laufposen und eine Standpose, jeweils mit und ohne Last. Die Ladung bleibt separat eingefärbt. Nahansicht, Berufsanimationen und Kämpfer verwenden das Gelenkmodell. main.gd und ai_visual.gd markieren die Kämpfer.
- landscape.gd gruppiert den Boden in 16 × 16 Felder. Bei einer Änderung von Höhe, Wasser oder Bodenfarbe werden die betroffenen Meshes einschließlich eines Randes von drei Feldern erneuert. Unveränderte Mesh-Ressourcen bleiben erhalten. Die Prüfung aller Felder, der Aufbau der Szenenknoten, Wasser und Vegetation verursachen bei Änderungen des Sichtbereichs weiterhin Kosten. Reine Baumänderungen aktualisieren die Vegetation. Die Farbtönung des Bodens folgt beim nächsten Geländeaufbau.
- test_m1.gd und die interne Startprüfung zählen die Dreieckspunkte über alle Abschnitte. Der Sollwert bleibt 18 Punkte pro Feld. test_m9_ground.gd vergleicht den lokalen Neuaufbau mit einem vollständigen Neuaufbau. test_m9.gd prüft 78 Posen sowie Ladung, Detailwechsel und Berufswechsel.

## Messungen wiederholen

Im Projektordner mit der vorhandenen Engine ausführen. Die Messskripte schreiben Bilder nach ../M9-Messungen. Die Tests erzeugen lokale Prüfdaten, daher eine separate Kopie verwenden.

```zsh
engine="$HOME/Drei-Reiche-M2-Test-20261228/Godot.app/Contents/MacOS/Godot"
mkdir -p ../M9-Messungen
RUN=wiederholung "$engine" --script benchmark_m9.gd
"$engine" --script benchmark_m9_live.gd
"$engine" --headless --script benchmark_m9_changes.gd
```

Der synthetische Test misst 120 Bildintervalle nach dem Aufwärmen. Die Messung schließt die Zeit für das Bildschirmfoto aus. Die Bildschirmanzeige auf dem Foto stammt aus der Aufwärmphase. Für den Vergleich gelten die Protokolle. Der Live-Test startet über das Spielmenü und setzt Gebäude und Straßen über die regulären Spielaktionen. Der Änderungstest setzt Baumzahlen direkt und löst den normalen Aktualisierungspfad aus.

## Ergebnisse auf Apple M4 mit Godot 4.8, OpenGL Compatibility

Die 31 Tests liefen ohne protokollierte Fehler durch. Der Stresstest mit 1.000 Figuren und 200 Gebäuden bei Zoom 54 sank von 90,992 auf 32,136 ms im Median und von 94,698 auf 41,544 ms am 95. Perzentil. Die letzte Stichprobe ergab 9.391 statt 49.970 Zeichenaufrufen. Das Ziel von 33 ms am 95. Perzentil bleibt unter dieser Last offen.

Die kleine Siedlung auf 128 × 128 Feldern bei Zoom 34, Seed 707, sechs Gebäuden einschließlich Baustellen und vier Straßen erreichte über zehn Minuten 81,1 FPS im Mittel, 21,607 ms am 95. Perzentil und 670,36 ms als schlechtestes Einzelbild. 218 Lieferungen wurden verbucht. Die Ursache des Ausreißers ist ungeklärt. Der höchste Wert des Godot-Zählers für statischen Speicher lag bei 187,81 MiB. Der Test misst keine große funktionierende Stadt. Die Menüaktionen bis zur Rückkehr aus dem Kartenaufbau dauerten 217, 828 und 3265 ms für 64, 128 und 256 Felder je Seite.
