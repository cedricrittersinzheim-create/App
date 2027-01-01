#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <input-macos.zip> <output.dmg> [version]" >&2
  exit 1
fi

INPUT_ZIP="$1"
OUTPUT_DMG="$2"
VERSION="${3:-1.4.0}"

STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT

unzip -q "$INPUT_ZIP" -d "$STAGE_DIR"
ln -s /Applications "$STAGE_DIR/Applications"

cat > "$STAGE_DIR/LIESMICH.txt" <<EOF
Drei Reiche · Werkstatt (Version $VERSION) — macOS Installation
==============================================================

1. Ziehen Sie die App "Drei Reiche · Werkstatt · Küstenreiche.app"
   in den Ordner "Applications" (Programme).

2. Hinweis zu macOS Gatekeeper:
   Diese App ist nicht digital signiert oder notarisiert.
   Falls macOS beim ersten Start eine Warnung anzeigt:
   Rechtsklick auf die App -> "Öffnen" -> erneut "Öffnen" bestätigen
   (oder unter Systemeinstellungen -> Datenschutz & Sicherheit -> "Dennoch öffnen").
EOF

mkdir -p "$(dirname "$OUTPUT_DMG")"
rm -f "$OUTPUT_DMG"

genisoimage -V "Drei Reiche Werkstatt" -D -R -apple -no-pad -quiet -o "$OUTPUT_DMG" "$STAGE_DIR"
ls -lh "$OUTPUT_DMG"
