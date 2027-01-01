#!/bin/zsh
set -e
cd "$(dirname "$0")"
projekt="$PWD/Drei-Reiche-Werkstatt"
engine="$HOME/Drei-Reiche-M2-Test-20261228/Godot.app/Contents/MacOS/Godot"
if [[ ! -x "$engine" ]]; then
  for candidate in "$PWD/Godot.app/Contents/MacOS/Godot" /Applications/Godot.app/Contents/MacOS/Godot; do
    if [[ -x "$candidate" ]]; then engine="$candidate"; break; fi
  done
fi
if [[ ! -x "$engine" ]]; then
  echo "Godot 4.8 fehlt. Bitte die vorhandene M2-Engine behalten oder Godot 4.8 installieren."
  exit 1
fi
if [[ ! -f "$projekt/project.godot" ]]; then
  echo "Projektordner Drei-Reiche-Werkstatt fehlt."
  exit 1
fi
if [[ ! -d "$projekt/.godot/imported" ]]; then
  "$engine" --headless --path "$projekt" --editor --import --quit
fi
exec "$engine" --path "$projekt" "$@"
