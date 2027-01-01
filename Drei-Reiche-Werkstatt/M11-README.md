# Drei Reiche · M11

Über „Drei Reiche M11 starten.command“ im Ordner Dokumente starten. Die vorhandene Godot-4.8-Installation aus dem M2-Ordner wird weiterhin benötigt. Die neue Kopie schreibt ihre Spielstände in ~/Library/Application Support/Drei-Reiche-M11.

## Orientierung

- In der Lobby steuert „Siedlung“, „Nah“ oder „Übersicht“ den ersten Bildausschnitt. Der Hintergrund ist eine eigene 3D-Szene.
- Links „Ansicht“ öffnen, um Bauplätze, Wirtschaft oder Militär einzublenden. Im Baukatalog ein Gebäude wählen und mit T drehen. Das Raster zeigt die drei Wegachsen. Rechtsklick beendet ein Werkzeug.
- Frei platzierte Fahnen brauchen einen freien Wegpunkt Abstand. Gebäudeeingänge und das Teilen vorhandener Wege sind davon ausgenommen, damit bestehende Produktionsketten funktionieren.
- Bei ausgewählten Gebäuden wechseln die Pfeile zwischen gleichartigen Bauwerken. Die Minikarte und der Warenknopf liegen unten rechts.
- „Waren“ zeigt 13 Warengruppen. Unterwegs zählen sowohl wartende als auch getragene Waren. „Geliefert“ zählt quittierte Lieferungen seit Spielbeginn. „Früher“ und „Später“ ändern den Rang beim Abholen.

## Grafik und Nachweise

Die Gebäudemodelle stammen aus der M10-Kopie. M11 ergänzt prozedurale Materialien, einen größeren sichtbaren Maßstab, überarbeitete Vegetation, Ufer, Wasser und eigene Palmen. Die Aufnahmen im Ordner M11-Bilder stammen aus Godot. preview_m11.gd baut drei Beispielsiedlungen mithilfe der lokalen Bauplanung bei beschleunigter Simulation. Die Bilder sind keine Spielstände. test_m11.gd prüft die Wirtschaftsansicht und Warenpriorität. Die Testprotokolle stehen in M11-Bilder/Endtests.

Als Referenzen für die Bedienung dienten das [Handbuch, insbesondere S. 17–19](https://www.mogelpower.de/manuals/Die_Siedler_Aufbruch_der_Kulturen_Manual.pdf) und der [Leitfaden zum Wegebau](https://www.siedlercommunity.de/siedler-adk/wegebau/). M11 übernimmt ausgewählte Bedienprinzipien. Die eigene Wirtschaft, die drei Reiche und das lokale Spiel bleiben erhalten.
