# Drei Reiche · Teststand M22 bis M26

Doppelklick auf „Drei Reiche M26.1 starten.command“. Die Godot-Installation im M2-Ordner wird weiterhin benötigt. M26 hat seinen eigenen Speicherordner. Die Vorlage bridge.jpg stammt aus deinem hochgeladenen Menübild. Sie ist im lokalen Projekt enthalten. Das Wasser hat animierte Lichtreflexe. Das Bild ist keine frei drehbare 3D-Szene.

## Einzelspieler

Freies Siedeln, Gefecht gegen die KI und Kampagne sind unter Einzelspieler erreichbar. M öffnet im Spiel das Hauptmenü. Die drei Kapitel beginnen mit einer kurzen Kamerafahrt und einem Textauftrag. Jedes Kapitel ist frei anwählbar. Erst die Produktion im angeschlossenen Betrieb und die Zustellung im Hauptquartier schließen den Auftrag ab. Nach dem Erfolg führt „Nächstes Kapitel“ in die Auswahl. Speichern und Laden verwenden den gemeinsamen lokalen Spielstand.

1. Im Alpenbund ein Sägewerk anschließen und vier Bretter liefern.
2. Im Flussreich einen Brunnen anschließen und sechs Wasser liefern.
3. Im Hochland einen Bauernhof anschließen und acht Korn liefern.

In den Einstellungen lassen sich Musik und Spielgeräusche unabhängig schalten. Die kurze, für Drei Reiche erzeugte Instrumentalmelodie wiederholt sich. Die vorhandenen räumlichen Arbeits- und Naturgeräusche bleiben aktiv.

## Lobby für zwei Personen

Nur im vertrauten lokalen Netz benutzen. Beide Rechner benötigen M26.1. Die Verbindung nutzt UDP 28426 ohne Verschlüsselung. Der sechsstellige Code dient zur Raumwahl.

1. Der Gastgeber startet eine Partie, drückt M und wählt Lobby → Gastgeber.
2. Der Gast wählt Lobby, trägt lokale IP und Code ein und klickt Beitreten.
3. Der Gastgeber wählt Zur Karte. Solange er sich im Menü befindet, ruht die Simulation.
4. Der Gast wählt „3D-Karte öffnen“. Er sieht Bestände und Prioritäten für sechs Waren, Spielzeit, Straßen und Gebäude. Er kann die Reihenfolge der Lieferungen anpassen und Holzfäller, Bauernhof, Brunnen oder Steinbruch automatisch platzieren lassen. Die Karte und die Simulation laufen beim Gastgeber. Beide teilen ein Reich. Der Gast kann einen Bauplatz auf seiner eigenen 3D-Karte anklicken. Die Straße wird automatisch geplant. Links ziehen verschiebt die Karte, rechts ziehen dreht sie. Das Mausrad oder die Zwei-Finger-Geste zoomt. Die Gastansicht zeigt eigene Gebäude, Baustellen, Straßen, Fahnen und Träger. Kämpfe, gegnerische Truppen und individuelle Berufsanimationen bleiben in der Gastgeberansicht.
5. Über Lobby → Trennen die Verbindung schließen. Ein neuer Spielstart oder das Laden einer Partie trennt die Sitzung ebenfalls.

## Tests

Die Protokolle und Bildschirmaufnahmen stehen im Ordner M26.1-Test. Der Netzwerktest nutzt zwei separate Godot-Prozesse auf demselben Mac. Der 35-Sekunden-Test mit sechs Bauten und vier Straßen auf 128 × 128 Feldern ist eine kleine Leistungsstichprobe. Tests auf zwei Geräten sowie Langzeittests großer Städte stehen aus.

## Ergänzung M26.1

Die Tests test_site261.gd und test_m261.gd verwenden zwei Prozesse auf einem Mac. Eine Stunde Simulation in long26.gd ergab 22 Gebäude der KI und 808 Lieferungen. Der separate synthetische Grafiktest mit 1.000 Personen und 200 Höfen erreichte 34,8 ms je Bild im Median und 37,0 ms am 95. Perzentil. Ein Langzeittest einer großen Stadt mit aktiver Grafik und zwei physischen Rechnern steht aus. Godot meldet bei einigen Programmenden verbleibende Audioobjekte.
