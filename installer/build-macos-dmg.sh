#!/usr/bin/env bash
# Baut aus dem macOS-Export (ZIP mit .app) ein komprimiertes UDIF-.dmg mit
# ad-hoc-signierter App und Applications-Verknüpfung.
#
# Benötigt: rcodesign (apple-codesign) sowie die Werkzeuge hfsplus und dmg aus
# libdmg-hfsplus. Pfade über Umgebungsvariablen RCODESIGN, HFSPLUS, DMGTOOL,
# EMPTY_HFS (leeres HFS+-Vorlagenabbild aus libdmg-hfsplus/test/empty.hfs).
#
# Verwendung: installer/build-macos-dmg.sh <input-macos.zip> <output.dmg> [version]
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <input-macos.zip> <output.dmg> [version]" >&2
  exit 1
fi

INPUT_ZIP="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
mkdir -p "$(dirname "$2")"
OUTPUT_DMG="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
VERSION="${3:-1.4.0}"

TOOLS="${INSTALLER_TOOLS:-/workspace/godot-tools}"
RCODESIGN="${RCODESIGN:-$TOOLS/rcodesign/rcodesign}"
HFSPLUS="${HFSPLUS:-$TOOLS/libdmg-hfsplus/build/hfs/hfsplus}"
DMGTOOL="${DMGTOOL:-$TOOLS/libdmg-hfsplus/build/dmg/dmg}"
EMPTY_HFS="${EMPTY_HFS:-$TOOLS/libdmg-hfsplus/test/empty.hfs}"

for t in "$RCODESIGN" "$HFSPLUS" "$DMGTOOL" "$EMPTY_HFS"; do
  if [ ! -e "$t" ]; then
    echo "FEHLER: Werkzeug fehlt: $t" >&2
    exit 1
  fi
done

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "$WORK_DIR"' EXIT
STAGE_DIR="$WORK_DIR/stage"
mkdir -p "$STAGE_DIR"

unzip -q "$INPUT_ZIP" -d "$STAGE_DIR"
APP_PATH="$(find "$STAGE_DIR" -maxdepth 1 -name '*.app' -print -quit)"
if [ -z "$APP_PATH" ]; then
  echo "FEHLER: Keine .app im Export-ZIP gefunden." >&2
  exit 1
fi

# Ausführbare Datei muss ausführbar sein (ZIP von Godot setzt das bereits).
chmod -R u+rwX,go+rX "$APP_PATH"
find "$APP_PATH/Contents/MacOS" -type f -exec chmod 755 {} +

# Ad-hoc-Signatur des gesamten Bundles (Universal-Binary beider Architekturen,
# Ressourcen über Contents/_CodeSignature/CodeResources versiegelt).
# Ohne Signatur startet macOS auf Apple Silicon die App nicht.
"$RCODESIGN" sign "$APP_PATH"
if [ ! -f "$APP_PATH/Contents/_CodeSignature/CodeResources" ]; then
  echo "FEHLER: Bundle-Signatur fehlt (CodeResources nicht erzeugt)." >&2
  exit 1
fi
MAIN_BIN="$(find "$APP_PATH/Contents/MacOS" -type f -perm -u+x -print -quit)"
SIG_INFO="$("$RCODESIGN" print-signature-info "$MAIN_BIN" 2>/dev/null || true)"
ARCH_COUNT="$(grep -c 'sub_path: macho-index' <<<"$SIG_INFO" || true)"
ADHOC_COUNT="$(grep -c 'flags: CodeSignatureFlags(ADHOC)' <<<"$SIG_INFO" || true)"
echo "Signatur: $ADHOC_COUNT von $ARCH_COUNT Architektur(en) ad-hoc signiert."
if [ "$ARCH_COUNT" -eq 0 ] || [ "$ADHOC_COUNT" -ne "$ARCH_COUNT" ]; then
  echo "FEHLER: Nicht alle Architekturen sind ad-hoc signiert." >&2
  exit 1
fi

ln -s /Applications "$STAGE_DIR/Applications"

cat > "$STAGE_DIR/LIESMICH.txt" <<EOF
Drei Reiche · Werkstatt (Version $VERSION) — macOS Installation
==============================================================

1. Ziehen Sie die App in den Ordner "Applications" (Programme).

2. Erster Start:
   Die App ist ad-hoc signiert, aber nicht von Apple notarisiert.
   Deshalb beim ersten Start NICHT doppelt klicken, sondern:
   Rechtsklick auf die App -> "Öffnen" -> im Dialog erneut "Öffnen".
   Falls macOS die App trotzdem blockiert:
   Systemeinstellungen -> Datenschutz & Sicherheit -> "Dennoch öffnen".
   Danach startet die App per Doppelklick.
EOF

# Größe des HFS+-Abbilds: Inhalt + 64 MiB Reserve, mindestens 64 MiB.
CONTENT_KB="$(du -sk "$STAGE_DIR" | cut -f1)"
SIZE_BYTES=$(( (CONTENT_KB + 65536) * 1024 ))

HFS_IMG="$WORK_DIR/image.hfs"
cp "$EMPTY_HFS" "$HFS_IMG"
"$HFSPLUS" "$HFS_IMG" grow "$SIZE_BYTES" > /dev/null
"$HFSPLUS" "$HFS_IMG" addall "$STAGE_DIR" --symlinks=clone_link > /dev/null

rm -f "$OUTPUT_DMG"
"$DMGTOOL" -c zlib dmg "$HFS_IMG" "$OUTPUT_DMG" > /dev/null

if [ "$(tail -c 512 "$OUTPUT_DMG" | head -c 4)" != "koly" ]; then
  echo "FEHLER: $OUTPUT_DMG ist kein UDIF-Abbild (koly-Signatur fehlt)." >&2
  exit 1
fi
echo "UDIF-DMG erstellt:"
ls -lh "$OUTPUT_DMG"
