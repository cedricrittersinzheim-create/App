#!/bin/zsh
set -eu
cd "${0:A:h:h}"
if [[ -z "${BLENDER:-}" && -x /Applications/Blender.app/Contents/MacOS/Blender ]]; then BLENDER=/Applications/Blender.app/Contents/MacOS/Blender; fi
blender="${BLENDER:-$PWD/../Werkstatt-Test/tools/Blender/Blender.app/Contents/MacOS/Blender}"
folder=$(mktemp -d)
"$blender" -b --factory-startup --python-exit-code 1 --python tools/blender_fixture.py --python tools/blender_export.py -- building/alpine/well "$folder"
python3 tools/check_delivery.py "$folder"
mkdir -p abnahme/blender
cp "$folder"/{alpine_well.glb,paket.json} abnahme/blender/
