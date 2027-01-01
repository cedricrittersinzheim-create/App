#!/bin/zsh
set -eu
cd "${0:A:h:h}"
export DR_SHOTS="$PWD/abnahme"
engine="${GODOT:-$HOME/Drei-Reiche-M2-Test-20261228/Godot.app/Contents/MacOS/Godot}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp -cR . "$work/game"
sed -i '' "s|^config/custom_user_dir_name=.*|config/custom_user_dir_name=\"DR-Abnahme-$$\"|" "$work/game/project.godot"
"$engine" --path "$work/game" --audio-driver Dummy --quit-after 600 --script test_defense_view.gd >abnahme/defense_render.log 2>&1
grep DEFENSE_PASS abnahme/defense_render.log
