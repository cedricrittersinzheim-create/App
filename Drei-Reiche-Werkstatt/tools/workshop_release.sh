#!/bin/zsh
set -eu
cd "${0:A:h:h}"
engine="${GODOT:-$HOME/Drei-Reiche-M2-Test-20261228/Godot.app/Contents/MacOS/Godot}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
out="$PWD/../Werkstatt-Vorschau-131"
mkdir -p "$out" "$work/stage"
app="$work/stage/Drei Reiche Werkstatt.app"
cp -cR "../Drei Reiche Werkstatt.app" "$app"
cp -cR . "$work/game"
touch "$work/game/abnahme/.gdignore" "$work/game/tools/.gdignore"
sed -i '' 's/short_version="0.52"/short_version="1.3.1"/;s/version="52"/version="131"/' "$work/game/export_presets.cfg"
pack="$app/Contents/Resources/Game.pck"
rm "$pack"
"$engine" --headless --path "$work/game" --export-pack macOS "$pack" >abnahme/pack131.log 2>&1
[[ $(stat -f %z "$pack") -gt 330000000 ]]
plutil -replace CFBundleShortVersionString -string 1.3.1 "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string 131 "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
mkdir -p "$work/home"
HOME="$work/home" "$app/Contents/MacOS/Game" --main-pack "$pack" --headless --script "$PWD/tools/close_probe.gd" --quit-after 600 >abnahme/launch131.log 2>&1
if grep -E "ERROR|SCRIPT ERROR" abnahme/launch131.log; then exit 1;fi
HOME="$work/home" "$app/Contents/MacOS/Game" --main-pack "$pack" --headless --script "$PWD/tools/packed_probe.gd" --quit-after 600 >>abnahme/launch131.log 2>&1
grep CLOSE_PASS abnahme/launch131.log
grep PACKED_PASS abnahme/launch131.log
if grep -E "ERROR|SCRIPT ERROR" abnahme/launch131.log; then exit 1;fi
pkgbuild --component "$app" --install-location /Applications --identifier local.dreireiche.werkstatt --version 131 "$out/Drei Reiche Werkstatt.pkg"
pkgutil --payload-files "$out/Drei Reiche Werkstatt.pkg" |grep "Resources/Game.pck"
hdiutil create -quiet -volname "Drei Reiche Werkstatt" -srcfolder "$work/stage" -format UDZO "$work/game131.dmg"
hdiutil verify "$work/game131.dmg" >abnahme/image131.log
cp "$work/game131.dmg" "$out/Drei Reiche Werkstatt.dmg"
echo RELEASE_PASS
