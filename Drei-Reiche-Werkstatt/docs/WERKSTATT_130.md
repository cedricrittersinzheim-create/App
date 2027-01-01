# Drei Reiche · Werkstatt 1.3.0 · Vorschau 130

## Probespiel auf Apple Silicon

Öffne das DMG und kopiere die App in einen eigenen Testordner. Das PKG installiert in Programme und kann die vorhandene App aktualisieren. Nutze zum Vergleichen einen eigenen Speicherplatz, da beide Versionen dieselben Spielstände verwenden. Die App ist lokal signiert. Eine Apple-Notarisierung liegt nicht vor.

## Rundgang

1. Setze einen Bauernhof und schließe ihn an. Die Baustelle zeigt Absteckung, Planierung, Fundament, Gerüst, Rohbau und Dachbalken. Danach erscheint das fertige Modell. Die vier Verbrauchsphasen und Bauzeiten bleiben gleich. Die sieben Ansichten kombinieren gelieferte Modelle und erzeugte Bauteile.
2. Wähle einen besetzten Wachturm. Die goldene Zeile zählt anwesende Soldaten pro Rang. Vergleiche die Ist-Besatzung mit dem Ziel, während ein Soldat unterwegs ist.
3. Öffne nach einer Schlacht gegen die KI die Nachrichten. Die vier letzten Gefechte mit Ortsangabe führen per Klick zum Schauplatz. Ältere Spielstände ohne Koordinaten erhalten rückwirkend keine Ortsmarken.
4. Beobachte die Abstände der Kampfpaare, die Deckung und die Bewegung beim Arbeiten. Die Kampfwerte und die Zahl der Ränge bleiben gleich.

## Stand nach Arbeitsbereich

| Bereich | Geändert oder geprüft | Offen |
|---|---|---|
| M101–106 | Rangzeile für Wachgebäude, Symbole für Soldaten und Werkzeuge, Karten und Baukatalog geprüft | Einzelne Waren nutzen allgemeine Symbole. Weitere grafische Produktionsabläufe fehlen. |
| M107–108 | Klickbare Gefechtshistorie, Kamerasprung und Minikarte im Bildtest | Erweiterte Kamerasteuerung und Archiv für zivile Meldungen |
| M109–115 | Ufersteine bei hoher Dichte, bestehende Natur- und Beleuchtungsfunktionen geprüft | Zusätzliche Pflanzenarten und Bildvergleich aller Jahreszeiten |
| M116–118 | Sieben sichtbare Zustände einschließlich Fertigstellung, Prüfung der vier Verbrauchsphasen bei drei Völkern | Eigene Zwischenmodelle für jedes Gebäude und jede Stufe |
| M119–121 | Zeitlicher Verlauf der Arbeitsbewegungen und Deckung im Nahkampf | Individuell animierte Tätigkeiten für jedes importierte Modell und Ausweichbewegungen |
| M122–125 | Breitere Formation, vier Paare gleichzeitig im Test, KI-Rückeroberung geprüft | Zusätzliche Karten, Strategieprofile und Gefechte mit mehr Paaren |
| M126–127 | Zusätzliche 16 Sekunden im eingebauten Musikstück, externer Titel hat Vorrang | Weitere Stücke und neue Startszene |
| M128–130 | Grafiklast, Langzeitsimulation, lokale Netzwerktests und Paketprüfung | Zweiter Mac, echte Netzwerkpartie, Installation und Update auf einem weiteren System, Notarisierung |

## Grenzen der Messungen

Die Grafikprobe fügt einer pausierten Szene 200 Modelle und 600 animierte Figuren hinzu. In fünf Sekunden bei 1440 × 900 wurden auf einem M4 rund 58 Bilder pro Sekunde und maximal 2572 Zeichenaufrufe je Bild gemessen. Der Test misst keine Wirtschaftssimulation dieser Stadtgröße. Der separate Langzeittest simuliert sechs Stunden mit aktiver KI und passivem Spieler, einem Rohstoffausfall und anschließendem Speichervergleich.

Beim erzwungenen Beenden des kurzen Starttests meldete Godot vier verbliebene Objekte. Der zusätzliche Test des gepackten Spiels prüft die drei Hauptquartiere, Holzfäller, Inventar und Warensymbol.

Der abschließende Durchlauf in abnahme/final130.txt enthält 71 bestandene Prüfungen und eine CPU-Messung. Vier weitere lokale Netzwerkprüfungen stehen in abnahme/loop130.txt. Beim Start aus dem schreibgeschützten DMG bestand die Grafikprobe. Beim Beenden meldete Godot zwei verbliebene Objekte. Die Ursache bleibt offen.
