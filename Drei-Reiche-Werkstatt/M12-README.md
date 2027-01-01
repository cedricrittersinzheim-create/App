# Drei Reiche · M12

Doppelklick auf „Drei Reiche M12 starten.command“ im Ordner Dokumente. Die Kopie verwendet die Godot-4.8-Engine aus der M2-Installation und eigene Spielstände unter ~/Library/Application Support/Drei-Reiche-M12. M11 bleibt erhalten.

## M12 ausprobieren

Für den Bildausschnitt der Beispielwelt „Einzelspiel“, Kartensamen 707, Größe 64 × 64 und Kamera „Nah“ wählen. Die drei Beispielaufnahmen zeigen später gewachsene Siedlungen. Der Starter öffnet die Lobby. Die Aufnahmen sind keine mitgelieferten Spielstände.

- Beim Alpenbund trägt das Haupthaus einen Glockenaufbau, bei den Hochlandclans zwei Türme und beim Flussreich einen gestuften Dachaufsatz. Holzstapel, Getreidereihen, Fässer, Markisen und Standarten unterscheiden die Betriebe. 42 der 98 bisherigen GLB-Modelle erhalten beim Laden zusätzliche 3D-Geometrie. Die Quelldateien bleiben unverändert.
- Ab Kameragröße 38 wechselt die Darstellung statischer Bauten zu einer vereinfachten Materialansicht. Die Zusatzteile verschwinden im Fernbereich. Gebäude mit bewegten Rädern und Mühlen behalten getrennte Bauteile.
- Die Landschaft zeigt Gestein an steileren Hängen, Sand an niedrigen Ufern und feine Bodenstruktur in der Nähe. Eine zusätzliche Höhenvariation verändert die gerenderte Oberfläche. Feldwahl, Straßen und Platzierung der Modelle nutzen dieselbe Oberfläche. Die logischen Geländehöhen der Simulation bleiben erhalten.
- Arbeiter beugen beim Gehen die Knie, tragen Lasten mit angewinkelten Armen und drehen die Schultern. Holzfällen, Steinabbau, Pflanzen und Hämmern haben eigene Bewegungsabläufe. Die Zeiten folgen der Simulation.

## Prüfung

Die Bilder und Protokolle liegen unter „M12-Bilder“. preview_m11.gd baut in der M12-Kopie selbstständig drei Siedlungen über die vorhandene Bauplanung auf. test_m12.gd prüft die Modellabdeckung, den gemeinsamen Modellcache und den Wechsel zwischen naher und ferner Ansicht am Haupthaus. benchmark_m12.gd nutzt wie M11 eine synthetische Szene mit 1.000 Figuren und 200 Bauernhöfen bei Zoom 54. Die Messung erfasst 120 Bildintervalle nach dem Aufwärmen. benchmark_m12_live.gd startet dagegen über das Menü eine kleine aktive Siedlung.

Am Apple M4 lag der Median im Stresstest bei 33,51 ms gegenüber 34,50 ms vor dem Umbau. Das 95. Perzentil lag bei 38,61 ms gegenüber 41,16 ms. Die letzte Stichprobe verzeichnete 3.365 Zeichenaufrufe gegenüber 9.415. Ein separater 35-Sekunden-Lauf bei Zoom 15 mit sechs Bauten einschließlich Baustellen und vier Straßen auf 128 × 128 Feldern ergab im Mittel 102,94 FPS und 17,27 ms am 95. Perzentil. Für größere, länger laufende Städte bleibt die Bildrate offen.
