# Menschliche Figuren

Zwölf skelettierte GLB-Figuren für Alpenbund, Hochlandclans und Flussreich, jeweils vier Varianten (Männer und Frauen unterschiedlichen Alters). Die Körpergröße beträgt 1,75–1,88 m.

## Herkunft und Lizenz

- Körper, Morphs, Skelett und Gewichtung: MakeHuman/MPFB2, CC0 1.0 (https://static.makehumancommunity.org/mpfb.html).
- Haut-, Augen- und Haartexturen, Augen, Augenbrauen, Haare und Schuhe: MakeHuman System Assets, CC0 1.0 (https://static.makehumancommunity.org/assets/assetpacks/index.html).
- Ausgangsanimationen: Quaternius, Universal Animation Library, CC0 1.0 (https://quaternius.itch.io/universal-animation-library). Diese Animationen wurden auf das MakeHuman-Skelett übertragen. Tragen, Hacken und Hämmern wurden auf Grundlage der übertragenen Bewegung ergänzt.
- Kleidung und Stoffatlas wurden für dieses Spiel erstellt.

CC0 1.0: https://creativecommons.org/publicdomain/zero/1.0/

## Aufbau

Jede GLB enthält die Animationen `idle`, `walk`, `run`, `carry`, `carry_idle`, `chop`, `hammer`, `soldier_idle` und `attack`.
Netze haben drei Detailstufen (`_LOD0`, `_LOD1`, `_LOD2`). Körper, zivile Kopfbedeckung, Bauschürze, Soldatenrüstung und Spielerumhang sind getrennte Netze.
Die gemeinsam genutzten Texturen liegen in `textures/`. `human_visual.gd` und `worker.gd` steuern Materialien, Rollen, Ausrüstung, Animationen und Detailstufen.

Die Erzeugungsskripte liegen in `Drei-Reiche-Werkstatt/tools/humans/`. Sie erwarten MakeHuman/MPFB2, die System-Assets und die Universal Animation Library unter `/workspace/human-assets/`. Aufruf mit Blender 4.2:

```sh
python3 textures.py
blender -b --python build.py
```
