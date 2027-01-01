# Werkstatt · Einzelspieler

Mit „Drei Reiche Werkstatt Probespiel.command“ im Ordner Dokumente startet die bearbeitete Projektfassung. Sie nutzt den Speicherordner der Werkstatt. Die bisherige App bleibt unverändert.

Unter Einzelspieler im freien Spiel öffnet „Editor“ die Landschaft. Wähle HQ und klicke mindestens acht Felder vom Kartenrand entfernt. Beim Versetzen erzeugt die Karte den Startbereich mit den Rohstoffen neu. Speichern übernimmt diese Auswahl für Volk, Größe und Startwert. „Standard“ setzt HQ und Landschaft zurück. „Zurücknehmen“ widerruft jeweils den letzten Pinselstrich. Wald, Fels und Wiese lassen sich mit einem, sieben oder 19 Feldern bearbeiten. Geschützte Felder bleiben erhalten.

Die Option „Wechsel · 10 min“ wechselt nach jeweils zehn simulierten Minuten zwischen Sommer und Winter. Die feste Auswahl bleibt möglich. Auf der Minikarte bewegt Ziehen mit gedrückter linker Maustaste die Kamera.

## Materialien

Im aktiven paket.json kann neben assets das optionale Objekt materials stehen. Die Schlüssel 0 bis 5 stehen für Wand, Dach, Stein, Holz, Glas und Beschlag. Die Werte der vier Zahlenfelder liegen zwischen 0 und 1. Fehlende Werte verwenden die bisherigen Vorgaben. Die Nahansicht verwendet die Parameter beim nächsten Start. Das Beispiel zeigt einen Ausschnitt eines Pakets.

```json
{"materials":{"1":{"pigment":"#8d4429","surface_roughness":0.65,"metal_fraction":0,"reflectance":0.4,"relief_strength":0.5}}}
```
