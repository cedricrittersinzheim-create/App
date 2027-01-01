#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <input-linux.x86_64> <output.tar.gz> [version]" >&2
  exit 1
fi

INPUT_BIN="$1"
OUTPUT_TAR="$2"
VERSION="${3:-1.4.0}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

STAGE_ROOT="$(mktemp -d)"
trap 'rm -rf "$STAGE_ROOT"' EXIT

PKG_NAME="Drei-Reiche-Werkstatt-${VERSION}-Linux-x86_64"
PKG_DIR="$STAGE_ROOT/$PKG_NAME"
mkdir -p "$PKG_DIR"

cp "$INPUT_BIN" "$PKG_DIR/Drei-Reiche-Werkstatt.x86_64"
chmod +x "$PKG_DIR/Drei-Reiche-Werkstatt.x86_64"
cp "$SCRIPT_DIR/assets/drei-reiche-icon.png" "$PKG_DIR/drei-reiche-werkstatt.png"
cp "$SCRIPT_DIR/LICENSE-CREDITS.txt" "$PKG_DIR/LICENSE-CREDITS.txt"

cat > "$PKG_DIR/drei-reiche-werkstatt.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Drei Reiche · Werkstatt
GenericName=3D-Aufbauspiel
Comment=3D-Aufbauspiel auf Sechseck-Feldern mit Endlosspiel, Kampagne und Dorfrundgang
Exec=~/.local/share/drei-reiche-werkstatt/Drei-Reiche-Werkstatt.x86_64
Icon=drei-reiche-werkstatt
Categories=Game;StrategyGame;Simulation;
Terminal=false
StartupWMClass=Drei Reiche · Werkstatt · Küstenreiche
EOF

cat > "$PKG_DIR/install.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
SRC_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/drei-reiche-werkstatt"
ICON_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps"
DESKTOP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"

mkdir -p "$APP_DIR" "$ICON_DIR" "$DESKTOP_DIR"
cp "$SRC_DIR/Drei-Reiche-Werkstatt.x86_64" "$APP_DIR/"
chmod +x "$APP_DIR/Drei-Reiche-Werkstatt.x86_64"
cp "$SRC_DIR/LICENSE-CREDITS.txt" "$APP_DIR/"
cp "$SRC_DIR/drei-reiche-werkstatt.png" "$ICON_DIR/drei-reiche-werkstatt.png"

sed "s|Exec=.*|Exec=$APP_DIR/Drei-Reiche-Werkstatt.x86_64|" "$SRC_DIR/drei-reiche-werkstatt.desktop" > "$DESKTOP_DIR/drei-reiche-werkstatt.desktop"
chmod +x "$DESKTOP_DIR/drei-reiche-werkstatt.desktop"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$DESKTOP_DIR" || true

echo "Drei Reiche · Werkstatt wurde nach $APP_DIR installiert."
EOF
chmod +x "$PKG_DIR/install.sh"

cat > "$PKG_DIR/uninstall.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
APP_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/drei-reiche-werkstatt"
ICON_FILE="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps/drei-reiche-werkstatt.png"
DESKTOP_FILE="${XDG_DATA_HOME:-$HOME/.local/share}/applications/drei-reiche-werkstatt.desktop"

rm -rf "$APP_DIR" "$ICON_FILE" "$DESKTOP_FILE"
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$(dirname "$DESKTOP_FILE")" || true
echo "Drei Reiche · Werkstatt wurde deinstalliert."
EOF
chmod +x "$PKG_DIR/uninstall.sh"

cat > "$PKG_DIR/README-Linux.txt" <<EOF
Drei Reiche · Werkstatt (Version $VERSION) — Linux (x86_64)
===========================================================

Direkt starten:
  ./Drei-Reiche-Werkstatt.x86_64

In das Anwendungsmenü installieren:
  ./install.sh

Deinstallieren:
  ./uninstall.sh
EOF

mkdir -p "$(dirname "$OUTPUT_TAR")"
tar -czf "$OUTPUT_TAR" -C "$STAGE_ROOT" "$PKG_NAME"
ls -lh "$OUTPUT_TAR"
