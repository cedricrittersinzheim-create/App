# Drei Reiche · M10

Doppelklick auf „Drei Reiche M10 starten.command“ im Ordner Dokumente. Die Engine liegt weiterhin in der M2-Installation. Eigene Speicherdateien liegen unter ~/Library/Application Support/Drei-Reiche-M10.

## Erste Siedlung

1. Im Einzelspiel den Alpenbund wählen. Für kurze Wege zum Ausprobieren eignen sich 64 × 64, Kartensamen 707 und Kamera „Nah“. „Pausiert“ lässt Zeit für die Planung. Mit 1× läuft die Wirtschaft an.
2. Unter „Baukatalog · 3D-Ansicht“ das Sägewerk auswählen. Bei Bedarf den Größenfilter auf „Alle Größen“ stellen. T dreht Bauplatz und Eingang. Grün erlaubt das Bauen, Rot zeigt ein Hindernis. Das gelbe Feld markiert die Fahne. Linksklick setzt das Gebäude, Rechtsklick oder Esc beendet das Werkzeug.
3. Die Baustelle auswählen, „Weg zum Haupthaus planen“ anklicken und den Vorschlag an der goldenen Zielfahne bestätigen. Alternativ mit „Weg“ zwei Fahnen und bei Bedarf Zwischenpunkte anklicken. Umschalt beim Abschließen setzt nach Möglichkeit alle vier Schritte zusätzliche Fahnen.
4. Eine goldene Fahne braucht Anschluss, eine rote hat keine freie Warenkapazität. Die normale Kulturfarbe zeigt einen verbundenen Platz mit freier Kapazität. Mit „Auswahl“ lassen sich Waren, Reservierungen und Gebäudestatus ansehen.
5. Träger laufen vom Haupthaus an den Anfang ihres Wegabschnitts. Der Bauarbeiter folgt dem Netz, sobald sein Werkzeug geliefert ist. Anmarsch und Baufortschritt werden gespeichert. Die neuen Fußwege gelten für vom Spieler vergebene Transport- und Bauaufträge. Die KI und weitere Berufe behalten ihre bisherigen Abläufe.

## Gefecht

Ein besetztes Wachgebäude und ein sichtbares gegnerisches Ziel sind nötig. „Angriff“ wählen, Truppenstärke festlegen, eigenes Wachgebäude und anschließend Feindziel anklicken. „Alle Soldaten“ kann die eigene Stellung räumen. Die Anzeige nennt Ausrückende und Reserve. Die Kampfstärke hängt von Rang und Kultur ab. Bei Gleichstand gewinnt der Verteidiger. Pro Ziel ist nur ein eigener Angriff gleichzeitig möglich. Das Gefecht ist lokal gegen die KI.

## Prüfung

Die Bildschirmfotos im Ordner M10-Pruefung stammen aus Godot. test_m10.gd prüft den vollständigen Bauablauf einschließlich Speichern und Laden. test_m10_flags.gd prüft die Fahnenzustände. test_m10_military.gd prüft die Reserve und einen doppelten Angriff. Spielzeit wird in den Tests teilweise durch direkte Simulationsschritte vorgezogen.
