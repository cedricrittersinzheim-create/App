# Modelle für die Werkstatt

## Vom Entwurf zur Lieferung

Die lokale Referenz ist der Schlüssel building/Kultur/Gebäudetyp. Das Manifest enthält Maße und Anschlusspunkte. Die aktuelle Hexgeometrie verwendet 0,84 m je Feld in X und 0,82 m in Z für den sichtbaren Baukörper. Die Höhe folgt der gleichförmigen Einpassung des bisherigen Modells. Das sind Vorgaben für diese Werkstatt.

Blender verwendet Z nach oben. Der Eingang blickt vor dem Export nach −Y, im GLB nach +Z. Positionen von Rädern und Flügeln bleiben lokal an ihren Achsen. Rotation und Skalierung anwenden. Keine negativen Skalierungen, keine Kameras, keine Lichtquellen. Glatte und harte Kanten prüfen. UV0 auf Nähte, Verzerrung, Texeldichte und unnötige Überlappungen kontrollieren.

Das Blender-Skript bearbeitet nur die in der Hintergrundsitzung geladene Szene und überschreibt weder .blend noch vorhandene GLBs. Für statische Bauteile ohne Eltern, Constraints oder aktive Modifier. Drehbare Einzelteile als separate, passend benannte Objekte ausgeben. Das Skript exportiert keine Keyframes. Eigene Animationsclips müssen separat integriert werden.

```sh
blender -b werkstatt.blend --python-exit-code 1 --python tools/blender_export.py -- building/alpine/well ./Lieferung
python3 tools/check_delivery.py ./Lieferung
```

Der zweite Schritt erwartet die angepasste paket.json im Lieferverzeichnis. Vorlagen und Farbkanäle stehen in GEBAEUDE_LIEFERLISTE.md. Der Prüfer für externe GLBs liest die in der Datei angegebenen Grenzen, UV-Koordinaten und Materialslots. Er erkennt keine in Farbtexturen gemalten Schatten. Korrekte Ausrichtung, tatsächliche Kanäle, Stil, Sichtbarkeit der Eingänge und bewegliche Teile zusätzlich in einer Ansicht von allen Seiten prüfen.

## Regeneration der eigenen Platzhalter

Zuerst eine Staging-Kopie des Ordners assets_m8 und von building_manifest.json herstellen. Die folgenden Schreibbefehle nur auf dieser Kopie ausführen. Die Werkzeuge erwarten die statischen, indizierten GLBs des eigenen Generators. Keine fremden Lieferungen automatisch verändern.

```sh
python3 tools/repair_glb.py /Pfad/zur/Kopie
python3 tools/center_models.py /Pfad/zur/Kopie
```

Die Reparatur entfernt doppelte oder kollabierte Dreiecke innerhalb eines Meshs und projiziert fehlende UVs pro Fläche. Anschließend die geprüfte Kopie übernehmen, Godot neu importieren und den Modelltest erneut ausführen. Bei geänderten Maßen auch die Dimensionswerte im Manifest aktualisieren. Die früheren Blender-Grenzen beschreiben die Ausgangsdatei vor der Zentrierung.

## Prüfungen

Im Projektordner mit Python 3 und Godot 4.8 ausführen. Die lokalen Ausführungsskripte verwenden macOS, APFS-Kopien und den vorhandenen Godot-Pfad. GODOT kann auf eine andere ausführbare Datei zeigen.

```sh
python3 tools/economy.py
python3 tools/handbook.py --check
python3 tools/delivery.py --check
python3 tools/glb_check.py
python3 tools/regression.py
python3 tools/loopback.py
tools/screens.sh
```

Ohne --check schreiben handbook.py und delivery.py ihre erzeugten Dateien neu. glb_check.py prüft standardmäßig die Geometrie der aktiven Platzhalter. Mit --strict werden zusätzlich alle gemeldeten Material- und Detailstufenlücken sowie ältere GLBs als Fehler behandelt. Die automatische Godot-LOD-Erzeugung wird separat in test_m8_assets.gd geprüft. Der Code für externe Pakete lädt nur lokal eingebettete GLBs. Er ersetzt keine formale Lieferprüfung. Die Messung läuft in einer pausierten Teststadt über fünf Sekunden pro Kamerastufe. Eine höhere Gebäudedichte und laufende Wirtschaft müssen separat gemessen werden.

## Lokaler Exporttest

tools/blender_check.sh verwendet bevorzugt /Applications/Blender.app, ersatzweise die lokale LTS-Version im Werkstatt-Testordner. Die Variable BLENDER kann beide überschreiben. Der Test erzeugt einen eigenen Quader in den Maßen des Brunnens und schreibt ein Prüfpaket unter abnahme/blender. tools/check.sh verify_blender_pack prüft den Import in Godot ohne Änderung des aktiven Werkstatt-Pakets. tools/walk.sh erzeugt die beiden Spielbilder für den Arbeitsweg.
