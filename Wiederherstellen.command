#!/bin/zsh
set -eu
cd "${0:A:h}"
for target in "Drei-Reiche-Werkstatt/lieferung.zip" "Werkstatt-Vorschau-131/Drei Reiche Werkstatt.dmg" "Werkstatt-Vorschau-131/Drei Reiche Werkstatt.pkg"; do
  digest=$(awk -v path="$target" 'substr($0,67)==path {print $1}' SHA256.txt)
  [[ -n "$digest" ]] || exit 1
  if [[ -f "$target" ]]; then
    printf '%s  %s\n' "$digest" "$target" | shasum -a 256 -c -
    continue
  fi
  tmp=$(mktemp "$target.XXXXXX")
  trap 'rm -f "$tmp"' EXIT
  cat "Teile/${target:t}"/block-* > "$tmp"
  [[ "$(shasum -a 256 "$tmp" | cut -d ' ' -f1)" == "$digest" ]] || { echo "Fehler bei $target"; exit 1; }
  mv -n "$tmp" "$target"
  trap - EXIT
done
shasum -a 256 -c SHA256.txt
