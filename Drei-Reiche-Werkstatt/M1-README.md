# Drei Reiche — M1 Terrain & Kamera (Hex)
Eigenständige native Projektkopie aus der verifizierten Alpha05. Alpha05 wurde nicht verändert. Nur Meilenstein M1, kein M2, kein Charakter-LOD.

## Start
ZIP entpacken; Godot 4.8 Desktop öffnen, `project.godot` importieren, F5. Offline. Native macOS-App/Signierung noch nicht erstellt. Altes Projekt und alte Saves separat; M1 speichert `user://drei_reiche_m1_hex.save`, interne Version 51. 
Kultur/Seed/Kartengröße 64², 128², 256² wählen. Gebäude frei platzieren, T = 60° Rotation (6 Richtungen), Flaggen manuell, Wege über benachbarte Hexfelder klicken. Grün = gültiger Grundriss, gelb = Eingang, rot = ungültig. HUD zeigt Bauklasse und konkrete Begründung. Maus-/Trackpad-Rad zoomt stufenlos, WASD/Pfeile aus bisheriger Logik (WASD im aktuellen Input), Q/E orbitieren, mittlere Maustaste ziehen, R Kamera zurück. 53° Neigung. Wolken/Regen, Tageszeit, Naturdichte, Modelle und Warenwirtschaft wie in Alpha05.

## M1-Kern
- `hex_grid.gd`: ganzzahlige axiale Koordinaten q,r; sechs gleich lange Nachbarn, echte Würfelabstandsmetrik, Rundung, Rotation und Integer-Schlüssel gemeinsamer Eckpunkte. 64/128/256 sind axiale Parallelogramme (nicht rechteckig in Weltkoordinaten). Genau 6 Terrain-Dreiecke pro Feld, Ecken über jeweils 3 angrenzende Zentren gemittelt, baryzentrische Höhe an der tatsächlichen Meshoberfläche; präziser Ray-Triangle-Pick auch auf gemeinsamen Eckpunkten und sichtbarer Wasseroberfläche.
- `DATADAV/build_classes.json`: Flagge/klein/mittel/groß/Mine, jeweils maximaler Relief- und Nachbarhöhenunterschied; Straße eigener Steigungswert. Vorläufige Kalibrierung in Raster-Höheneinheiten, kein physischer Gradwinkel. Erzfelder nur mit erkundetem passendem Vorkommen; sichere benachbarte Eingangszelle, keine Belegung/Wasser/Wald/außerhalb Besitz. Drehbarer Grundriss verwendet tatsächliche Hex-Zellmenge, kein rechteckiger Test. Geologe/Fog/Besitz verwenden Hexdistanzen.
- `simulation.gd`: Hex-Topologie, Startergürtel, Bau-/Wegregeln, Besitz, Speichern/M1-Version. Vorhandene Rezepte, Transport-/Flaggenaufteilungs-/Ausbaulogik, drei Kulturen bleiben erhalten.
- `landscape.gd`: neue Terraintriangulation, exakte Höhen/Normalen, hexbasierte Wasser-/Vegetationspositionen, Terrain-Picking. `main.gd`: Hex-Kamerafokus, Voranzeige, Hex-Straßen/Marker/Besitz-Mesh, Modell-/Fundamentposition, Zoom/Pan und Spielstand.
- `test_m1.gd`: konkrete Abnahme. `test.gd`, `test_gameplay03.gd`, `test_integration.gd`, `test_nature05.gd`, `test_detail05.gd`: migrierte Regressionen. `render_snapshot.py`: Blender-Offlineansichten aus echten exportierten Godot-Szenen- und Vorschau-Dreiecken. Keine KI-Konzeptbilder oder GPU-Fensteraufnahmen.

## Abnahme auf Cloud-Linux, Godot 4.8
- 180 Karten 30 Seeds × 3 Kulturen × 64/128: identical Terrain-/Erz-Hashes pro Seed/Größe, je 4096/16384 Hexfelder, gültige HQ-Flagge; zusätzlich 256 erzeugt und vollständige Szene/Rebuild getestet.
- 100 Fälle je Bauklasse (insgesamt 500), 6 Drehungen, Grenzen/Relief/Steigung/Wasser/Wald/Belegung/Eingänge/Erzdiscovery, alle PASS.
- 720/720 korrekte Kamera-Picks (24 Rotationen × 3 Zoomstufen × 10 bekannte Felder), 100%; zusätzlich 61 Hexfelder × sechs innere Dreieckspunkte per vertikalem Strahl. Headless Kamera-Mathematik, nicht echtes GPU-Fenster.
- Vorherige Wirtschaft und Gameplay vollständig wiederholt, z.B. 12 Barren und 28 Brezeln geliefert, alle Kulturketten weiterhin produktiv; keine Änderung an Rezepten erforderlich. Wegeaufteilung erhält Ladungen/Positionen, automatisches Pflaster, Kulturunterschiede, Garrison, lokale Speicherung samt Wetter/Kamera; Vegetationsdichte und Rotor geprüft.
- Messwerte im M1-Abnahmetest.txt: 180 Generierungen 5895ms, 256-Generierung 195ms, 64-Mesh-Rebuild 346ms, 128 Setup/Szene 1520ms, 256 Setup/Szene 6216ms, 1000 Simulationsschritte 43ms bei 5 Gebäuden. Einzelmessungen in Cloud; kein Geräte-/FPS-Leistungsnachweis.
- Tatsächlich gerenderte Ansichten: M1-Hex-0.png Übersicht; M1-Hex-Bau-gruen.png gültiger 6-Feld-Hof mit Eingang; M1-Hex-Bau-rot.png blockierter Hof (Belegt); M1-Hex-Arbeiter.png Ausschnitt. Export `preview-hex.json` enthält originale Godot-Marker-Meshes plus Gründe.

## Sonstige Grenzen / nächste Zustimmung abwarten
Kein GPU-/Mac-/Touch-Test oder macOS-App an diesem Punkt. 256² Szene im Headless-Test geladen, reale Mac-Performance unbekannt; 128² empfohlen, bis Gerät getestet. Vollständiger Neuaufbau bei Weltänderungen dauert; Chunking/LOD, inkrementelles Rendering und räumliche Indexoptimierung später. Gebäudemodelle stehen auf logischen Hex-Footprints, detaillierte Kollisionshüllen und größere visuelle Assetkalibrierung später. Dekoration kosmetisch. Keine vollständige Wirtschaftsbalance, KI/Kampf, verteilte Lager, Schiffe, neue Arbeitskräfte-/Transport-/A*-Systeme, automatischer Wegbau oder M2 implementiert.

## Wiederholen
`godot --headless --path . --editor --import --quit`
`godot --headless --path . -- --smoke-test`
`godot --headless --path . --script test_m1.gd`
`godot --headless --path . --script test.gd`
`godot --headless --path . --script test_gameplay03.gd`
`godot --headless --path . --script test_integration.gd`
`godot --headless --path . --script test_nature05.gd`
`godot --headless --path . --script test_detail05.gd`
Optional: `godot --headless --path . -- --export-landscape` und `blender -b --python render_snapshot.py`. 
