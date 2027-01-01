# Drei Reiche · Werkstatt-Vorschau 101

Die Vorschau für Apple Silicon bündelt die erste Überarbeitung aus M101 bis M130. Sie ist eine Testversion. Die Zahlen in den Meilensteinen sind Arbeitsbereiche. Die Versionsnummer der App lautet 1.0.1.

## Testen

Die Datei „Drei Reiche Werkstatt.dmg“ öffnen und die App in einen eigenen Testordner kopieren. Zum Vergleichen die bisherige App behalten. Das PKG installiert in „Programme“ und kann eine vorhandene Werkstatt-Version aktualisieren. Beide verwenden das vorhandene Spielstandverzeichnis. Für den Vergleich vor dem Spielen einen eigenen Speicherplatz verwenden. Die App ist lokal signiert. Eine Apple-Notarisierung liegt nicht vor.

## Arbeitsstand

| Bereich | In der Vorschau | Weiter offen |
|---|---|---|
| M101–M104 | Kupferne Titelleiste, Waren mit Bestandszahlen, rote Engpässe, Werkzeugseite, aufgeräumte Hinweise | Vollständige Umstellung aller Gebäudetypen auf grafische Abläufe. Die Militärkarte verwendet weiterhin Textfelder. |
| M105–M106 | Größere Bauauswahl, Kosten beim Zeigen, zusätzliche gezeichnete Werkzeuge | Manche Artikel verwenden allgemeine Symbole. Die Bauauswahl nutzt Bilder und gerenderte Vorschauen. |
| M107–M108 | Zeitbegrenzte Kampfberichte im KI-Gefecht, Gefechtsmarken und korrekte Besitzerfarben auf der Minikarte | Anklickbare Meldungshistorie und weitere Kameraoptionen |
| M109–M115 | Farbvariation in Wiesen, dichtere Gräser, fünf Blütenfarben, Uferwellen, unregelmäßige Wege, kleinere Grenzsteine, Windbewegung, Schattenreichweite | Vollständige Pflanzenbibliothek, zusätzliche Uferobjekte, Sichtprüfung bei allen Jahreszeiten |
| M116–M118 | Das gelieferte Mühlrad dreht um seine lokale Achse. Vor der ersten Materialzahlung bleibt der eingerüstete Baukörper ausgeblendet. Produktionsanimationen berücksichtigen das Tempo. | Separate Modelle für alle sieben gewünschten Baustufen und individuelle Details je Werkstatt |
| M119–M121 | Laufgeschwindigkeit nach Last und Tempo, versetzte Ruheanimationen, Korrektur der Körperhöhe bei Arbeit und Kampf | Weitere Figurenvarianten, Ausweichbewegungen und vollständige Arbeitsfolgen für alle Berufe |
| M122–M125 | KI kann verlorene Posten zurückerobern. Tests zu Reserven, Verteidigung, Angriff und Transport | Größere Feldschlachten, strategische Profile und zusätzliche Karten. Neue Ränge und Fernkampf bleiben bis zur Regelentscheidung aus. |
| M126–M127 | Leisere Musik im Kampf, variierende Geräusche, einheitliche Kopfzeilen in Lobby und Optionen | Weitere Musikstücke und vollständige Überarbeitung der Startszene |
| M128–M130 | Kamera-Messungen, Langzeitlauf, Spieltests, DMG und PKG | Test auf einem zweiten Mac, echte Netzwerkpartie, Notarisierung, vollständiger Installations- und Aktualisierungstest |

## Prüfgrenzen

Der sechsstündige Endlostest simuliert eine aktive KI und ein passives Gegenüber. Nach 90 Minuten setzt der Test Bretter und Korn im KI-Lager auf null. Die Erholung wird bei Minute 180 geprüft. Bei Minute 360 folgen Speichern und Laden sowie ein Vergleich über weitere 500 Takte. Das ist keine sechs Stunden lange Grafikmessung.

Der Grafiktest misst je fünf Sekunden pro Kamerastufe mit zwölf Gebäuden bei 1440 × 900. Hohe Bevölkerungszahlen brauchen einen eigenen Belastungstest. Die Messung des Audiomixes verwendet den Dummy-Treiber.

Beim erzwungenen Programmende im Headless-Test meldete Godot vier verbliebene Audioobjekte. Bei der separaten Probe mit regulärem Beenden trat die Meldung nicht auf. Der direkte Start aus dem temporären Mount meldete eine macOS-Sandboxwarnung, der Grafiktest lief durch. Beim ausführlichen Import einiger glTF-Dateien meldete Godot fehlende Angaben zum Byteabstand und las die Daten dicht gepackt ein.

Die Tests für den Architekturaufsatz und die vereinfachten Figuren prüfen die eingebauten Ersatzmodelle separat von den gelieferten Dateien. Für das Mühlrad wird die tatsächliche räumliche Drehung geprüft. Die Netzwerkproben laufen mit zwei lokalen Prozessen.
