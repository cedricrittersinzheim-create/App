# M21 · Gegner-KI

Über „Drei Reiche M21 starten.command“ eine Partie gegen die KI starten. M20 und dessen Spielstände bleiben getrennt.

Die KI plant bei allen drei Völkern ein Granitbergwerk vor der Festung ein. Bei der Standortwahl gelten weiterhin Erkundung, Gelände und Versorgung. Ein eingenommener Turm zählt nicht mehr als eigener Standort.

Auf Leicht greift die KI nicht an. Auf Normal fordert sie bei einem anrückenden Gegner eine Palisade an, auf Schwer bereits vorsorglich. Dafür müssen ein Weg zum Hauptquartier und mindestens acht Bretter im Lager vorhanden sein. Der Bau verbraucht zwei tatsächlich angelieferte Bretter.

Für Angriffe vergleicht die KI sichtbare Ziele anhand der Duellregeln. Sie bevorzugt kurze Wege und geringe Verluste. Einen angegriffenen Posten lässt sie verteidigen. Sie kann eine letzte Wache entsenden, falls im Hauptquartier Ersatz bereitsteht. Die Prognose berücksichtigt keine Verstärkungen während des Marsches.

test_m21.gd prüft die Produktionskette mit vorgegebenen Bauaufträgen und das Angriffsergebnis. test_m6.gd prüft den autonomen Wirtschaftsaufbau sowie Speichern und Laden. Die Protokolle stehen im Nachbarordner M21-Tests.
