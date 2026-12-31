#!/bin/sh
# Re-trace every banked page at its ladder tier (Kelly, Dec 30). Run from the repo root.
# Needs: numpy pillow scipy opencv-python-headless (see tools/trace.py).
PY=${PY:-python3}
t() { f=$1; title=$2; tier=$3; world=$4; kind=$5; colors=$6; shift 6
      $PY tools/trace.py art/$f.jpg pages/$f.json --id $f --title "$title" --tier $tier --world $world --kind $kind --colors $colors "$@" | tail -2; }
t window-cat "Window Cat" quick cozy-cottage normal 7 --keep 320,292
t teapot-and-cups "Teapot & Cups" quick cozy-cottage normal 7
t garden-gate "Garden Gate" quick cozy-cottage normal 7
t reading-nook "Reading Nook" medium cozy-cottage normal 10
t kitchen-baking "Kitchen Baking" medium cozy-cottage normal 10
t rainy-porch "Rainy Porch" medium cozy-cottage normal 10
t bedroom-quilt "Bedroom Quilt" medium cozy-cottage normal 10
t cottage-at-sunset "Cottage at Sunset" detailed cozy-cottage twist 14
t attic-trunk "Attic Trunk" detailed cozy-cottage mystery 14
t whole-cottage-at-dusk "The Whole Cottage at Dusk" finale cozy-cottage normal 14
t giraffe-at-the-acacia "Giraffe at the Acacia" quick safari-sunset normal 7
t zebra-foal "Zebra Foal" quick safari-sunset normal 7
t protea-bloom "Protea Bloom" quick safari-sunset normal 7
t elephant-waterhole "Elephant Waterhole" medium safari-sunset normal 10
for f in tools/wake/*.json; do
  n=$(basename "$f" .json); [ "$n" = "window-cat" ] || $PY tools/wake.py "pages/$n.json" "$f"
done
$PY tools/wake.py pages/window-cat.json tools/wake/window-cat.json
