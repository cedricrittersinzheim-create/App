# M8 Natur und Wetter – Integrationsnotiz

## Unabhängige Änderung
Kopiere aus diesem M8-Natur-Entwicklungsordner ausschließlich:
`weather.gd`, `sky.gdshader`, `water.gdshader`, `ground.gdshader`, `foliage.gdshader`, `landscape.gd`, `nature_mesh.gd` und `test_m8_nature.gd`.
Keine Veränderungen an Wirtschaftssimulation, Hexfeldern, Abbau, Besitz, Gebäuden oder Bewegung.

Die neue visuelle Variable `weather.wetness` kann im bestehenden Save-Metadaten-Dictionary als `"wetness":weather.wetness` gespeichert werden. Nach Laden von `weather.rain` ergänze `weather.wetness=float(extra.get("wetness",weather.rain))`. Keine Änderung des Simulationsschemas nötig.

## Umsetzung
- Tag: Sonnenbogen und getrennte direkte/Umgebungsbeleuchtung. Nacht: direkte Sonne null; kühle Umgebung. Morgen-/Abenddämmerung warm. Wettermischung bleibt weich und deterministisch.
- Himmel: zweifach verwirbelte mehrskalige Wolkenformationen, sonnenabhängiger Helligkeitsverlauf und konfigurierter Bedeckungsgrad. Keine echte volumetrische Wolkensimulation.
- Regen: 680 schmale, transparente gestreckte Partikel im Fokusbereich, gemeinsamer Windvektor und dezente atmosphärische Trübung. Keine Regentropfenkollision oder Niederschlagspfützen-Geometrie. Kameradistanz 170 in Fog-Dichte berücksichtigt.
- Wetterbedingte Bodenfeuchte mit langsamer Trocknung und Materialglanz. Regen endet vor vollständiger Trocknung.
- Wasser: gleiche exakte Wasserflächen, Tiefe aus vorhandener baryzentrischer Geländehöhe als Vertex-Alpha (kein Material-Alpha), Uferfarbverlauf, windabhängige Wellen-Normalen und Regenschwingungen. Keine Wasserphysik oder echten Spiegelungen zugesagt.
- Natur: wärmere Wiesen-/Uferränder, schlanke/tiefe/breite Koniferen- und Laubbaumformen mit vorheriger Dreiecksanzahl, deterministische Größe/Rotation, gemeinsame Windböen mit Flaggen und Wasser. Große MultiMesh-Sätze über 128 Instanzen werden räumlich in 16er-Chunks aufgeteilt.
- Sparse/Normal/Dense bleiben erhalten. Kein zusätzliches Mesh pro Partikel; alte Baumstämme und Kronen bleiben instanziert.

## Abnahme
```bash
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://test_m8_nature.gd
godot --headless --path . --script res://test_nature05.gd
godot --headless --path . -- --export-landscape
blender -b -t 3 --python render_m8_nature.py
```
Headless M8_NATURE_PASS: Taglichtenergie 1.394810, Nacht direkte Sonne 0, Dämmerung 1, Regen >.8 und Partikel an, Abschalten der Effekte deaktiviert Partikel und Windmaterialparameter, Bodenfeuchte zwischen .4 und ursprünglicher Feuchte nach 6 Sekunden Sonne; 28 flache und 102 tiefe tatsächliche Wasservertices, unveränderte Hashes von Geländefeldern und Lagerbestand. M8_BATCH_PASS: 400 Instanzen vollständig in 3 räumlichen Rendering-Chunks. M7 NATURE05_PASS: 51.424 Dreiecke sparse, 196.046 normal, 219.924 dicht; dichte Natur 22 Instanzgruppen nach Chunking. Export dreier Kulturen pass (22/3/3 Gebäude, 21/2/2 Straßen).
Offline-Bilder beruhen auf tatsächlichen Godot-Höhen, Farbe, originalen Meshes, MultiMesh-Transformationen, realen Testspielständen und exportierten Wetterwerten; Blender rekonstruiert Shader-Eindruck. Nicht als Live-GPU-Screenshot bezeichnen. GPU-Shaderdarstellung und FPS auf Mac nicht getestet.

## Weitere Regression und CPU-Messung
M2 integration und M7 Joblogik: native PASS, einschließlich tatsächlichem Holz-/Steinpfad und Rücktransport, 400 identische Save-Replay-Ticks, Transportprioritäten, Wetterzustand und Paving/Flaggen.

`benchmark_m8_nature.gd`: Linux headless, synthetisch radius28 erkundet. 64: 2.248 erkundete Felder, 864/1.659 Instanzen, 201.168/748.194 Dreiecke, 13/41 Chunks, Full-Rebuild 581/578 ms (sparse/normal). 128: 2.437 erkundete Felder, 1.012/1.907 Instanzen, 233.704/861.260 Dreiecke, 24/56 Chunks, 2.339/2.050 ms Full-Rebuild. Solche Rebuilds können auf größeren Karten stören. GPU-Culling verbessert nur Rendering, nicht die CPU-Arbeit von `main.rebuild()`. Nächster konkreter Optimierungsschritt: Dirty-Chunk-Aktualisierung statt Full-Rebuild bei `sim.revision`; Gebäude- und Job-Visuals separat differenziell aktualisieren; danach auf Mac messen.
