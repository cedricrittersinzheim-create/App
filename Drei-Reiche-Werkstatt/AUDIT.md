# Werkstatt · Bestandsaufnahme

Phase 1 vor den Änderungen. Die Abnahme weiter unten hat Vorrang. „Fehlt“ umfasst fehlende Nachweise.

Bereich | Soll | Ist | Status | Datei | Maßnahme
---|---|---|---|---|---
Daten | Eine Quelle je Wert | Start, Wohnraum und Sieg im Code | Fehler | simulation.gd, realms.gd, ai_controller.gd | Daten auslagern
Waren | Alle Rezepte erreichbar | 78 Einzeltests mit Vorräten | Fehlt | test_recipes98.gd | Erreichbarkeit ohne zugesetzte Waren analysieren
Wege | Fracht, Träger und Staus | Regressionen vorhanden | OK | test_network262.gd | Wiederholen
Berufe | Werkzeug und Arbeitsplätze | Zuordnung im Katalog | OK | DATADAV/industry.json | Versorgung prüfen
Bau | Vier Phasen und Abriss | Tests vorhanden | OK | test_m20.gd | Wiederholen
Militär und KI | Natürlicher Abschluss mit Laden | Bisher teils künstliche Ereignisse | Fehlt | test_council.gd | Partie simulieren
Handbuch | Zahlen aus Daten | Verteilte historische Hinweise | Fehlt | M26-README.md | Generieren und vergleichen
Gebäude | Alle IDs, Ersatz und Anschlüsse | 113 GLBs, bei fehlendem Basisobjekt null | Fehler | m8_buildings.gd | Vertrag und Ersatz ergänzen
PBR | UV, Normalen, LOD, Materialprüfung | Keine vollständige Serienprüfung | Fehlt | building_manifest.json | Prüfskript
Beleuchtung | Einheitliche Belichtung | Dynamisches Wetter | Fehlt | weather.gd | Kamera und Messungen
Lieferung | Einzelvorgaben | Kein Lieferkatalog | Fehlt | asset_source/README-M8-Gebaeude.md | Aus Manifest ableiten
Abnahme | Nur Modelle offen | Frühere Ton- und FPS-Befunde | Fehlt | ../Pruefung-M1-M98 | Befunde getrennt halten

## Regelentscheidungen

Verglichen mit [Claude PLAN.md](https://github.com/cedricrittersinzheim-create/drei-reiche/blob/HEAD/PLAN.md) und den lokalen Meilensteintexten. Kein separates aktuelles Handbuch im Projekt.

- Vier Veteranen statt zwölf. Die bestehenden Garnisons- und Reservetests verwenden die lokale Balance.
- Rekrutierung in Kasernen statt im Haupthaus. So bleiben die drei unterschiedlichen Versorgungsketten erhalten.
- Eroberungspunkte und Zeitentscheidung statt Ausscheiden bei Gebietsverlust. Das Hauptquartier ist geschützt und liefert einen festen Gebietsanspruch.
- Acht Plätze pro Flagge stimmen überein. Das alte M26-Dokument nennt drei Kapitel, die aktuelle Kampagne hat neun. Der aktive Katalog und die Kapiteltests haben Vorrang vor den historischen Texten.
- Die eigene M8-Bibliothek bleibt Ersatz für externe Modelle. Die alte Zahl 98 beschreibt einen früheren Stand.

## Abnahme des bearbeiteten Projektordners

Stand nach den Tests. Die ursprüngliche App und die Installationspakete wurden nicht ausgetauscht. Keine Dateien aus Originalspielen entnommen. Der Codevergleich mit Claude war lesend. Der Ordner ist eine lokale Godot-Werkstatt ohne Git-Metadaten.

Bereich | Soll | Ist | Status | Datei | Maßnahme
---|---|---|---|---|---
Grunddaten | Alle Spielwerte datengesteuert | Startbestände, Ziele, Bevölkerung, Baufristen, Kampagne, Aufträge, Handelskosten, Reserven und Punkte ausgelagert. Einzelne Zeit-, Gelände- und KI-Konstanten bleiben | Fehlt | DATADAV, simulation.gd, ai_controller.gd | Verbliebene Konstanten einschließlich UI-Texte abgleichen
Produktionsketten | Ein- und Ausgaben | 78 Rezepte mit bereitgestellten Waren, Produktionsverbünde und statische Erreichbarkeit geprüft | OK | abnahme/test_recipes98.log, abnahme/test_m4.log, abnahme/economy.log | Mengenprüfung bei jeder Änderung
Endprodukte | Sinnvolle Verwendung | Felle im Alpenbund und Edelsteine als alternative Abgaben getestet | OK | abnahme/test_offerings.log | Spätere Balance beobachten
Lager und Wege | Transport und Rückstau | 12 Startwerte, Wegteilungen, Fracht, Prioritäten und Wiederaufnahme | OK | abnahme/test_network262.log | Regression wiederholen
Berufe und Werkzeuge | Geräte, Nahrung, Wohnraum | Gerätebindung, Produktionsvoraussetzungen, Wohnraum und 39 Berufsrollen geprüft | OK | abnahme/test_m4.log, abnahme/test_coast.log, abnahme/test_roles262.log | Gegen Spielstände prüfen
Flussreich | Keine zwingende Abhängigkeit von Brettern | Lokales Holz für Seefahrt und Palisade, Nachwuchs nach letzter Fällung getestet | OK | abnahme/test_coast.log, abnahme/test_river_forest.log | Alte Frachten behalten ihre Ladung
Bauen | Platz, Phasen, Abriss | Tests für alle drei Kulturen, Lagergrenzen, Ersatzweg und Bestätigung | OK | abnahme/test_m8_site.log, abnahme/test_acceptance.log | Weiterführen
Gebiet und Kampf | Reserve, Eroberung, Verteidigung | Versorgte Türme, Marsch, Besetzung und Palisade geprüft | OK | abnahme/test_m6_conflict.log, abnahme/test_m20.log | Weitere Karten testen
Partie | Start bis Ergebnis mit Speicherstand | Flussreich gegen schwere KI. Holzfäller gesetzt, bei Takt 12000 gespeichert und mit KI geladen. Niederlage bei 27000. Kein künstlich gesetzter Endstand | OK | abnahme/test_partie.log | Separater Siegtest mit vorbereiteten Ereignissen in test_council.gd
Kampagne | Alle Kapitel | Neun Ziele in Simulation bestanden | OK | abnahme/test_m23.log | Handbuch aus Kapiteldateien
Balance | Keine Blockade bei beliebigem Start | Produktionsgraph vollständig, keine Garantie für jede Karte und Baufolge. Alte Werftaufträge mit Brettern im Bestand wurden nicht migriert | Fehlt | tools/economy.py | Mehr langfristige Starts und alte Spielstände prüfen
Handbuch | Katalog und Regeln aktuell | Neugenerierung stimmt mit gespeicherter Ausgabe überein. Kein Beweis für alle fest kodierten Sonderfälle | OK | docs/HANDBUCH.md, abnahme/handbook.log | Nach Änderungen neu erzeugen
Geometrie | 113 aktive Gebäude | 270358 Dreiecke, maximal 29144 pro GLB. Keine gemeldeten Dubletten oder fehlenden UV-Sätze im aktiven Bestand. 113 Ursprünge zentriert | OK | abnahme/geometry.json, abnahme/test_m8_assets.log | UV-Überlappung und optische Güte separat prüfen
Archiv | Alle GLBs sauber | 10 ältere zusätzliche Dateien mit doppelten Flächen außerhalb des aktiven Gebäudekatalogs | Fehler | abnahme/other-glbs.json | Historische Quellen getrennt belassen
Materialien | Vollständige PBR-Kanäle | Die Platzhalter arbeiten überwiegend mit Farbwerten und Shadern. 107 ohne eingebettete Base-Color-Map. Allen fehlen eingebettete Normal-, Metall/Rauheit- und AO-Texturen | Fehlt | abnahme/strict.log | Strenge Prüfung gibt 1 zurück. Keine Freigabe als finale Assets
LOD | Entfernungsstufen | 112 Modelle mit importierten LOD-Daten. Hochland-Steinbruch bereits 388 Dreiecke. Keine expliziten LOD1-Knoten, Fernansicht per Engine | Fehlt | abnahme/test_m8_assets.log | Importierte Lieferdaten neu messen
Blender | Export und Import | Blender 4.5.9 und 5.3.1 haben den Testkörper exportiert. Godot erkennt fünf Materialkanäle der 5.3.1-Datei | OK | abnahme/blender53.log, abnahme/verify_blender_pack.log | Finale Lieferungen separat prüfen
Licht und Kamera | Drei Perspektiven | Filmisches Tonemapping, Belichtung 1.0, dynamisches Wetter, Metal-Aufnahmen | OK | abnahme/render.log | Keine Hochrechnung auf Großstädte
Modelleinbau | Datei und Manifest | Eigener Brunnen per Paket ersetzt. Ungültige und fehlende Lieferung, fehlende Basis sowie drei Marker an 113 Modellen geprüft | OK | abnahme/test_delivery.log | Externe Clips und individuelle Knoten separat abnehmen
Lieferung | Vollständige Liste | 113 eindeutige Verträge, Vorlage deaktiviert | OK | docs/GEBAEUDE_LIEFERLISTE.md | Erst nach schriftlicher Freigabe einsetzen
Netzwerktests | Lokaler Abgleich | Vier Paare aus Host und Gast über Loopback bestanden | OK | abnahme/loopback.txt | Keine Abnahme über zwei Geräte
Ton und Last | Reale Ausgabe und große Siedlung | Vorherige offene Befunde zur hörbaren Ausgabe und zur aktiven Stadt durch Kameratest nicht geklärt | Fehlt | ../Pruefung-M1-M98/logs | Getrennt messen

## Änderungen und Abwägungen

- Claude verwendet einen festen Eingang. Die Werkstatt behält sechs Drehungen einschließlich der Fahne, weil Wege und belegte Felder davon abhängen. Der Vergleichsstand hat 20 Takte je Sekunde. Hier bleiben es zehn, damit vorhandene Spielstände und Zeitziele passen.
- Das Flussreich hat weder Sägewerk noch Förster. Es nutzt Holz für neue Schiffe, Reisen und Palisaden. Die letzte Fällung löst vorbehaltlich eines freien Feldes die vorhandene Wachstumslogik aus. Das ist eine eigene Balancingentscheidung.
- Neue freiwillige Alternative zum Kornsegen ist ein Edelstein oder beim Alpenbund drei Felle. Der aktive Segen sperrt doppelte Bezahlung. Die Preise sind Projektentscheidungen und keine historischen Vorgaben.
- Die frühen Dokumente beschreiben gemeinsame Spielstände und drei Kapitel. Der aktuelle Stand hat mehrere Speicherplätze und neun Ziele. Die beiden Regelstände werden nicht vermischt.
- Die technische Prüfung liest Daten und Testausgaben. Sie bescheinigt keine vollständige künstlerische Qualität und keine Fehlerfreiheit für jede Spielsituation.

## Messung und Nachweise

Die letzte große Testserie enthält 52 erfolgreiche Skripte und ein Messskript. Der zusätzliche Abgabentest bestand separat, die betroffenen Küsten-, Rats- und M52-Tests wurden wiederholt. Nach Korrektur des Testendes im Standorttest wurden beide Rollen nochmals geprüft. Die isolierte Testkopie hat einen eigenen Benutzerdatenpfad und eine passende Pfadprüfung. Keine produktiven Speicherstände für diese Tests verwendet.

| Ansicht bei 1440 × 900 | FPS im Mittel | maximale Draw Calls |
|---|---:|---:|
| [Nah](abnahme/nah.png) | 60,48 | 3354 |
| [Mittel](abnahme/mittel.png) | 60,56 | 3788 |
| [Spielkamera](abnahme/spielkamera.png) | 87,20 | 1794 |

Apple M4, Godot 4.8, Metal Mobile, 12 Gebäude, pausierte Wirtschaft, 5 Sekunden je Bildausschnitt. Größte erkannte eingebettete PNG-Kante 256 Pixel. Das Budget für neue Lieferungen ist davon unabhängig. Die Start- und Prüfkommandos stehen in [PIPELINE.md](docs/PIPELINE.md).

## Nachprüfung · Wege vom Haupthaus und Baumenü

Die neuere Serie in abnahme/arbeiter.txt hat 55 erfolgreiche Testskripte und eine CPU-Messung. Die früheren Netzwerkprotokolle gehören zum vorigen Stand. Die Anzeige für freie Hämmer und die Menüauswahl wurden anschließend gezielt nachgetestet.

- Die Baustelle bestellt ab dem ersten verbundenen Takt den gesamten Restbedarf. Der tatsächliche Transport bleibt von Warenbestand, Trägern, freiem Platz und offenen Straßen abhängig. Die Bauphasen verbrauchen jeweils ihre Teilmenge. Fünf Hämmer stehen im neuen Startbestand bereit. Je angeschlossener Baustelle läuft höchstens ein Bauarbeiter, solange ein Hammer frei ist. Auch einige Berufe benötigen Hämmer. Ein gebundener Hammer wird nicht doppelt vergeben. Bereits verschickte ältere Bauwerkzeuge werden noch akzeptiert.
- Im Test mit zwei Hämmern und drei Baustellen starteten zwei Bauarbeiter. Alle Baustellen meldeten ihren Bedarf, später wurden alle drei fertig. Hämmer gelangten zurück. Der Holzfäller lief vom Hauptquartier über Straßen bis zur Fahne, sein Weg blieb beim Laden erhalten. Siehe [Test](abnahme/test_hq_walk.log), [Bauarbeiter](abnahme/Bauarbeiter.png) und [Holzfäller](abnahme/Holzfaeller.png).
- Ein Klick auf eine gelbe Markierung setzt direkt eine Fahne. Eine orange Gebäudemarkierung öffnet die passenden Baupläne. Ein Klick auf einen Plan setzt die Baustelle am gewählten Ort. [Klicktest](abnahme/test_direct_build.log).
- Der Blender-Test verwendet einen eigenen einfachen Prüfkörper, kein finales Brunnenmodell. Der Exporter weist auf einen gemeinsamen Textursampler hin. Die Werkstatt hat Base Color, Normal, Roughness, Metallic und AO im geladenen Material nachgewiesen. Das Testpaket ist nur im Prüfverzeichnis abgelegt.

## Nachprüfung von Wegen, Arbeit und Besatzung

Bereich | Soll | Ist | Status | Datei | Maßnahme
---|---|---|---|---|---
Fahnen | Direkt zum Wegebau | Vorschau und gebauter Verlauf stimmen im Test überein | OK | abnahme/test_saw_route.log | Gemeinsame Weggeometrie
Sägewerk | Staub und sichtbare Ausgabe | Zwei Bretter bis zur Fahne in der Hand, Spielstand geprüft | OK | abnahme/saw_render.log | Ausgabe nach Rückweg
Militär | Selbstständige Soldaten | Marsch, Speichern und Ankunft geprüft | OK | abnahme/test_marches.log | Warentransport durch Fußweg ersetzt

Die bisherige Staffelung 1/1/3 wurde wegen des gewünschten Größenunterschieds auf 2/4/8 geändert. Turm und Festung sind Balancing-Entscheidungen. Der Spähturm bleibt bei einem Platz. Der Kapazitätstest verwendet denselben angeschlossenen Standort für alle drei Stufen. Der separate Duelltest gibt jeder Seite einen Veteranen. Keine vollständige Neuabnahme des Spiels.

## Fahnen, Gebäude und Kampf mit der neuen Modelllieferung

Bereich | Soll | Ist | Status | Datei | Maßnahme
---|---|---|---|---|---
Eingang | Eine eigene Fahne | Ein bestehender Weg wird geteilt, eine freie Fahne bleibt erhalten | OK | abnahme/test_entrance.log | Anschließen, Abriss und erneutes Bauen getestet
Gebäudekarte | Bedarf, Personal, Ergebnis und Bedienelemente | 110 Detailkarten mit und ohne Baustelle aufgerufen, Hauptquartier mit Warenansicht | OK | abnahme/realms_render.log | Kaserne mit laufender Ausbildung aufgenommen
Modelle | Lieferung vollständig zuordnen | 113 Gebäude und 90 Figurenvarianten, zusammen 835 GLBs einschließlich Baustufen und LODs | OK | docs/MODELLZUORDNUNG.md | Importlauf und Bildstichproben
Abriss | Auch während Arbeit und Lieferung | Private Wege entfernt, befahrene Umschlagplätze bleiben erhalten | OK | abnahme/test_demolition.log | Bestätigung im Gebäudemenü, HQ geschützt
Soldaten | Bleibender Schaden | 100 LP, 32 Grundschaden, Verteidigung zuerst, ein Austausch je 1,1 s | OK | abnahme/test_combat_balance.log | Gemeinsame Regel für Simulation und KI
Turmeroberung | HQ schützen und Brandrettung ermöglichen | 10 Felder Schutz, 120 s Frist, Brunnen mit einem Holz gerettet | OK | abnahme/rescue_render.log | Ohne Bauplan abgebrannt
Rückkehr | Rang und LP erhalten | Identität und Verwundung nach Abriss und Wiederbesetzung geprüft | OK | abnahme/test_veteran.log | Veteranenreserve im Haupthaus

Die Kampfreihe kombiniert Angriffs- und Verteidigervolk, beide Ränge, Palisade und 13 Zeitschritte. 936 Durchläufe je Verhältnis sind deterministische Varianten. Die Ergebnisse sind keine empirischen Siegchancen. Im separaten Spieltest gegen vier Verteidiger hat der einzelne Hochländer einen Soldaten besiegt und wurde abgewehrt.

Die Abnahme betrifft die Werkstatt. Die Screenshots zeigen eingerichtete Testszenen im Spiel. Eine vollständige visuelle Einzelprüfung aller Varianten, eine lange Kampagne und ein neuer Installer sind nicht Teil dieses Testlaufs. Das Archiv mit zusätzlichen Waren und Warenbildern bleibt vollständig erhalten. Die Warendarstellung wurde nicht ausgetauscht.

## Direktversorgung und Rohstoffschilder

Die Warenumstellung ersetzt den früheren Stand zur Warendarstellung. Der Renderlauf in abnahme/goods_render.log prüft 46 GLBs und 92 PNGs, sechs Schilder und die Beförderung von Wasser und Korn zur näheren von zwei Brauereien trotz HQ-Vorrat. Ein erneut geladener Simulationszustand ergab gleiche Lieferbelege und Gebäudedaten. Reserven für feste Zutaten sind auf drei Rezeptdurchgänge ausgelegt. Das Archiv enthält auch Motive ohne eigene Spielware. Es wurden keine zusätzlichen Rezepte erfunden.

## Kasernenlager

Alle drei Völker können zwölf Einheiten je Zutat im Kasernenlager vorhalten. Im Test wurde die Ausbildung durch fehlende Schilde angehalten. Die übrigen Zutaten füllten sich bis zwölf. Ein angelieferter Schild ermöglichte einen Soldaten. Von jeder übrigen Zutat blieben elf Stück. Siehe abnahme/test_barracks_supply.log und abnahme/Kaserne.png.

## Werkstatt-Vorschau 101

[Arbeitsstand und offene Punkte zu M101–M130](docs/WERKSTATT_101.md)

| Bereich | Soll | Ist | Status | Datei | Maßnahme |
|---|---|---|---|---|---|
| Gebäudekarten | Verbrauch und Lager lesbar | Mengen und Warnfarben, 110 Karten aufgerufen | OK | abnahme/realms_render.log | Weitere manuelle Sichtprüfung |
| Endlosbetrieb | Wiederanlauf nach Engpass | Warenfluss erholt sich, Vergleich nach Laden | OK | abnahme/test_endurance.log | Weitere Karten |
| Rendering | Drei Zoomstufen messen | Zwölf Gebäude bei 1440 × 900 | OK | abnahme/lighting_render.log | Große Städte ergänzen |
| Mac-Paket | Spiel und Liefermodelle laden | Gepackte App mit Metal gestartet | OK | abnahme/dmg_launch.log | Zweitgerät prüfen |
| Harte Beendigung | Keine verbliebenen Referenzen | Vier Audioobjekte im erzwungenen Headless-Abbruch | Fehler | abnahme/dmg_verbose.log | Audio-Lebensdauer bei Abbruch untersuchen |
| Verteilung | Bestätigtes Upgrade auf frischem System | Lokal gebaut, keine Notarisierung | Fehlt | tools/workshop_release.sh | Separater Installationstest |

## Vorschau 130

[Änderungen, Prüfumfang und offene Arbeiten M101–M130](docs/WERKSTATT_130.md)

## Werkstatt 1.3.1

[Prüfergebnisse und verbleibende Punkte](docs/WERKSTATT_131.md)
