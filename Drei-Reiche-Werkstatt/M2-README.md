# Drei Reiche — M2 Flaggen, Wege, Träger
Eigenständige native Projektkopie von geprüftem M1-Hex. M1 und frühere Spielstände sind unverändert. **Nur M2.** Keine neue M3/M4-Produktion oder Charakter-LOD.

## Start und Bedienung
ZIP entpacken; Godot 4.8 Desktop öffnen, `project.godot` importieren, F5. Offline. Native macOS-App/Signierung nicht erstellt. Kultur/Seed/Kartengröße 64²/128²/256² wählen. Gebäude frei platzieren, T=60° drehen, Flaggen setzen und Wege Flagge zu Flagge über einzelne Nachbarhexes manuell anklicken. Eine zusätzliche Flagge an einer Strecke teilt diese. WASD/Pan/Orbit Q/E/Mausrad wie M1. Klick auf Flagge im Auswahlmodus: Anzahl wartender Waren, reservierte Plätze, Kapazität und Inhalt. Klick auf Weg: Typ, transportierte Einzelwaren, Träger-ID, Ladezustand, ggf. Lasttier und Wartegrund. Gebäudeauswahl zeigt fehlende Bestellungen und bereits unterwegs befindliche Waren. Live-HUD zeigt Flaggenwaren/Rückstau/freie Tiere. Speichern/Laden lokal, neuer Pfad `user://drei_reiche_m2_logistics.save`, Format 52; M1-Format nicht überschrieben/kompatibel.

## M2-Regeln
- Jedes freigegebene Warenstück hat eine monotone stabile ID, Ressource, eindeutige Ziel-Flagge/-Gebäude, aktuelle Route. Ausschließlich Einzelwaren (n=1). HQ/Produktion geben nur tatsächlich zugelassene Stücke ab. Nicht abgegebene Erzeugnisse verbleiben im Ausgabepuffer, fehlende Bestellungen werden nachgefordert. Angeforderte Eingangsmenge umfasst unterwegs befindliche Stücke. Faire rotierende Gebäudereihenfolge verhindert fixe erste Priorität. Falsche Zielgutschriften und doppelte Lieferbelege abgewehrt. Finaler Beleg enthält ID, Ziel/Warentyp und Simulationstick.
- Flagge hat 8 Plätze. Eine lokale Eingangsreserve wird für durchlaufende Waren freigehalten (lokale Neuaufträge höchstens 7 inklusive Reservierungen); Zwischenstationen reserviert der Träger vor Abfahrt. Volle Folgeflagge: Warten, kein Verschwinden/Überlaufen. Auch bei außergewöhnlich blockierter Ankunft bleibt das Stück am Träger. Endziel liefert direkt ins existierende Gebäude-/HQ-Inventar, nicht in eine neue virtuelle Lagerstruktur. Lagerkapazität/regionale Lager sind spätere Meilensteine.
- Jeder WEGABSCHNITT hat genau einen Träger. Normal immer maximal 1 Ware, auch gepflastert. Automatisch gepflastert ab 16 tatsächlich transportierten Einheiten nur wenn Kultur es erlaubt. Leere Fahrten zählen nicht. Leere Träger warten, außer am anderen Ende wartet passende Ware.
- Vorläufig begrenzter Lasttierpool, keine Erzeugung vor M4: Alpen 2 Tiere ab 28 Waren/Abschnitt, Hochland 1 ab 44, Fluss 2 ab 24. Teamkapazität inkl. Träger: Alpen/Hochland 2, Fluss 3. Zuteilung bei realer Ankunft nach Schwelle, sichtbares Tier trägt jedes Zusatzstück. Hochland bleibt unbefestigt und langsamer. Geschwindigkeit/Schwellen/Plätze/Kapazitäten in `DATADAV/logistics.json`.
- A* auf Adjazenzliste von echten Flaggenkanten, Heap, gewichtete Kante=Sekunden pro transportierbarer Einheit, zulässige Hex-Heuristik, bis 4096 Routen im Cache. Route-Cost berücksichtigt Tempo, Länge und Team-Kapazität, keine laufend neu gewichteten Staus. Cache invalidiert bei Verbindung, Teilung, Pflaster/Lasttier; wartende Stücke aktualisieren Route, aktive Stücke legen physisch Restsegment zurück. Teilung erhält vorhandene Träger-/Tier-ID, Position, Ladung, gepflasterten Zustand und Lieferhistorie; neuer Träger für zweite Teilstrecke, Tier nicht dupliziert.
- `load_animal.gd` originales stilisiertes animiertes Lasttier; jeder sichtbare Kistenplatz entspricht einem echten Stück. Farbige Flaggenkisten per MultiMesh, getrennt vom Terrain. Träger und Tier gehen entlang tatsächlicher Abschnitte, bleiben bei Stau stehen. Kein finaler Character-Look.

## Dateien
Neu: `DATADAV/logistics.json`, `logistics_graph.gd`, `load_animal.gd`, `test_m2.gd`. 
Geändert: `simulation.gd` (Einzelstücke, Reservierungen, Stop/Wartezustände, Transportkapazität, IDs, Belege, A*-Anbindung, Save), `main.gd` (Waren-/Tierdarstellung, HUD/Flaggeninfo, Projektspeicher, Export), `project.godot` (neuer Name), `test.gd` und `test_gameplay03.gd` (gleiche Outcomes, Einzelwaren-Zeiträume/strengere Tests), `test_integration.gd` (reale UI-Pfade, Tier/Flaggen-MultiMesh, Save), `render_snapshot.py` (gerenderte echte Exportdaten).
M1-Katalog, Hex-Terrain/-Kamera, Natur, Wetter, Gebäude-GLBs unverändert.

## Abnahme (Godot 4.8 Linux Headless)
- M2: echter voller Puffer 8/8 inklusive Reservierung und Wartezustand, danach 14/14 einzelne eindeutige zugestellte Waren bidirektional; keine Überfüllung/duplizierte ID, kein Verlust. 
- Gewichtet längere schnellere Route gewählt, Cache-Treffer, neu gewichteter Tier-/Pflasterweg und Teilung invalidiert. Teilungen beider Fahrtrichtungen mit exakter Trägerposition und stabilen Waren-/Tier-IDs. Save/reload mitten im Verkehr: 2000 weitere Ticks identischer Zustand.
- Highlands unbefestigt, normale Träger 1, Lasttier real beladen 2/2/3 (Alp/Highlands/Fluss). Echte Garrison-Einzellieferung erweitert Gebiet.
- Prior economy: 12 Barren, 36 Brezeln, Holz/Bretter/Farm, Bergbau, Ziegel, Wolle etc. produktiv. 1000 Simulationsschritte mit 5 Gebäuden im tatsächlichen Test ca. 160 ms. 
- M1: 180/180 Seed/Kulturen, 500/500 Bau, 720/720 Picking, volle 256²-Szene; alle drei Szenenstarts sowie Wetter, Natur, Modelle, Mühle-Rotor, reale Spielbedienung und Save. Neun Wetterzustände weiterhin exportiert.
- Isolierter synthetischer 1000-Abschnitts-Graph (nicht normaler Besitzaufbau), 999 echte einzelne Waren: 200 Ticks in ca. 484 ms, 28 angekommen und die übrigen 971 physisch in Puffern/auf Trägern, eindeutige Belege und Invarianten vollständig geprüft. Dieser Benchmark misst Laufzeit und Erhaltung im aktiven Engpass, nicht die Komplettentleerung der 999 Waren. Messungen variieren.
- Vollständige Logdatei `M2-Abnahmetest.txt`. Die PNGs sind Blender-Render der **tatsächlich exportierten** Godot-Meshes, Tier-/Trägertransformen, Flaggenkisten und Testzustände. `M2-Logistik-Arbeiter.png` zeigt realen Tierträger mit 2 einzelnen Kisten; `M2-Logistik-Stau-8-von-8.png` tatsächlichen vollständig gefüllten Zwischenpuffer. Keine Live-GPU-Screenshots; kontrollierte Testkorridore sind keine normale große Siedlung.

## Grenzen 
Linux Headless, **kein Mac-/iOS-GPU-/FPS-Test, kein Nachweis 60fps**. 128² empfohlen für erstes Gerätetestspiel. Adversarial vollständig gesättigte zyklische Netze nicht formal deadlock-frei bewiesen; getesteter 8/8 bidirektionaler Rückstau löst sich korrekt. Reservierung schützt auch vor konkurrierenden Ankünften. Keine Lagerkapazität im HQ, keine Weglöschung, kein Tierzucht-/Rekrutierungssystem, keine M3/M4, keine neue KI/Kampf, kein endgültiges Figurenrig. Mesh/Flaggen-Visualisierungen werden bei Änderungen neu aufgebaut; langfristige Optimierung/Chunking und Begrenzung der Belegshistorie noch offen. Keine Garantie für native Mac-Leistung. Weitere Entwicklung erst nach ausdrücklichem Weiter.

## Tests ausführen
`godot --headless --path . --editor --import --quit`
`godot --headless --path . -- --smoke-test`
`godot --headless --path . --script test.gd`
`godot --headless --path . --script test_m1.gd`
`godot --headless --path . --script test_gameplay03.gd`
`godot --headless --path . --script test_integration.gd`
`godot --headless --path . --script test_nature05.gd`
`godot --headless --path . --script test_detail05.gd`
`godot --headless --path . --script test_m2.gd`
Optional Export: `godot --headless --path . -- --export-landscape`, `blender -b --python render_snapshot.py`, und `godot --headless --path . -- --export-landscape --congested`, `blender -b --python render_snapshot.py -- --congested`.
