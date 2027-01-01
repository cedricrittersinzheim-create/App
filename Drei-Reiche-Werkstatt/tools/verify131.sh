set -eu
d=$(mktemp -d)
mkdir -p "$d/home" "$d/mount"
hdiutil attach -nobrowse -readonly -mountpoint "$d/mount" "../Werkstatt-Vorschau-131/Drei Reiche Werkstatt.dmg" >/dev/null
trap 'hdiutil detach "$d/mount" >/dev/null; rm -rf "$d"' EXIT
base="$d/mount/Drei Reiche Werkstatt.app"
codesign --verify --deep --strict "$base"
HOME="$d/home" "$base/Contents/MacOS/Game" --main-pack "$base/Contents/Resources/Game.pck" --audio-driver Dummy --script "$PWD/tools/packed_probe.gd" --quit-after 600 >abnahme/dmg131_launch.log 2>&1
grep PACKED_PASS abnahme/dmg131_launch.log
tail -6 abnahme/dmg131_launch.log
