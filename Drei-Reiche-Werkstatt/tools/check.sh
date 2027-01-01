#!/bin/zsh
set -eu
cd "${0:A:h:h}"
engine="${GODOT:-$HOME/Drei-Reiche-M2-Test-20261228/Godot.app/Contents/MacOS/Godot}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p abnahme
cp -cR . "$work/game"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"DR-Abnahme-$$\"|" "$work/game/project.godot"
for test in "$@"; do
 log="abnahme/$test.log"
 "$engine" --path "$work/game" --headless --script "$test.gd" --quit-after 500 >"$log" 2>&1
 tail -4 "$log"
 if grep -Eq 'ERROR|Assertion failed' "$log" || ! grep -q PASS "$log"; then exit 1;fi
done
