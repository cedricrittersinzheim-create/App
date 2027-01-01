#!/bin/zsh
set -eu
cd "${0:A:h:h}"
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
pkgutil --expand-full "../Werkstatt-Vorschau-131/Drei Reiche Werkstatt.pkg" "$d/expanded"
app=$(find "$d/expanded" -name "Drei Reiche Werkstatt.app" -type d -print -quit)
test -n "$app"
codesign --verify --strict --deep "$app"
test "$(plutil -extract CFBundleVersion raw -o - "$app/Contents/Info.plist")" = 131
mkdir -p "$d/home"
HOME="$d/home" "$app/Contents/MacOS/Game" --main-pack "$app/Contents/Resources/Game.pck" --headless --script "$PWD/tools/packed_probe.gd" --quit-after 600
