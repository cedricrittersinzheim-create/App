#!/usr/bin/env bash
# Stellt vor dem Export sicher, dass alle aus GLB-Modellen extrahierten Texturen
# (gltf/embedded_image_handling=1) vorhanden sind.
#
# Hintergrund: Godot legt beim Import von GLB-Dateien mit eingebetteten Bildern
# die Texturen als eigene Dateien neben das Modell (z. B. hq_alpine_wall_nor.jpg).
# Diese Dateien sind nicht im Git eingecheckt. Liegt ein alter .godot-Importcache
# vor, ohne dass diese Dateien existieren, hält Godot die Modelle für bereits
# importiert, erzeugt die Texturen nicht neu, und der Export enthält sie nicht.
# Folge im Spiel: "No loader found for resource: res://assets_m8/.../hq_*.jpg".
#
# Verwendung: installer/prepare-export.sh <godot-binary> <projektordner>
set -euo pipefail

GODOT="${1:?Godot-Binary fehlt}"
PROJECT="${2:?Projektordner fehlt}"

# Committed shared building textures must exist before Godot imports anything.
shared_check() {
  if [ -f "$PROJECT/tools/shared_building_textures.py" ]; then
    (cd "$PROJECT" && python3 tools/shared_building_textures.py --verify)
  fi
}
shared_check

count_missing() {
  python3 - "$PROJECT" <<'PY'
import json, struct, glob, os, sys
root = sys.argv[1]
missing = []
for g in sorted(glob.glob(os.path.join(root, '**', '*.glb'), recursive=True)):
    rel = os.path.relpath(g, root)
    if rel.startswith('.godot' + os.sep) or rel.startswith('abnahme' + os.sep):
        continue
    imp = g + '.import'
    if not os.path.exists(imp):
        continue
    with open(imp, encoding='utf-8') as f:
        if 'gltf/embedded_image_handling=1' not in f.read():
            continue
    data = open(g, 'rb').read()
    if data[:4] != b'glTF':
        continue
    ln = struct.unpack('<I', data[12:16])[0]
    doc = json.loads(data[20:20 + ln])
    stem = g[:-4]
    for im in doc.get('images', []):
        if 'bufferView' not in im:
            continue
        name = im.get('name', '')
        if not any(os.path.exists(stem + '_' + name + e) for e in ('.jpg', '.png', '.webp')):
            missing.append(rel + ' -> ' + name)
print(len(missing))
for m in missing[:10]:
    print('  fehlt:', m, file=sys.stderr)
PY
}

MISSING="$(count_missing)"
echo "Fehlende extrahierte GLB-Texturen vor Import: $MISSING"

if [ "$MISSING" -gt 0 ] && [ -d "$PROJECT/.godot" ]; then
  echo "Veralteter Importcache ohne extrahierte Texturen – lösche $PROJECT/.godot und importiere neu."
  rm -rf "$PROJECT/.godot"
fi

"$GODOT" --headless --path "$PROJECT" --import > /tmp/prepare-export-import.log 2>&1 || true

MISSING="$(count_missing)"
echo "Fehlende extrahierte GLB-Texturen nach Import: $MISSING"
if [ "$MISSING" -gt 0 ]; then
  echo "FEHLER: Extrahierte Texturen fehlen weiterhin. Export abgebrochen." >&2
  tail -n 30 /tmp/prepare-export-import.log >&2
  exit 1
fi

shared_check

# Verify that Godot actually produced imported resources for every shared texture.
python3 - "$PROJECT" <<'SHARED_PY'
import glob, os, re, sys
root=sys.argv[1]
missing=[]
for imp in sorted(glob.glob(os.path.join(root,"assets_m8","shared","*.import")) + glob.glob(os.path.join(root,"assets_m8","world","*.import"))):
    text=open(imp,encoding="utf-8").read()
    m=re.search(r'^dest_files=\[(.*)\]$',text,re.M)
    dests=re.findall(r'"(res://[^"]+)"',m.group(1)) if m else []
    if not dests or any(not os.path.isfile(os.path.join(root,d[6:])) for d in dests):
        missing.append(os.path.relpath(imp,root))
if missing:
    print("FEHLER: Gemeinsame Texturen wurden nicht importiert:", ", ".join(missing),file=sys.stderr)
    sys.exit(1)
print("Gemeinsame Gebäudetexturen vollständig importiert.")
SHARED_PY
