#!/bin/bash
# Web export + sidecar files that live beside index.html (outside the pck). Usage: tools/export_web.sh [outdir]
set -e
REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$REPO/godot/build/web}"
export DISPLAY=:98; mkdir -p "$OUT"
cd "$REPO/godot"
/home/hatch/workspace/tools/bin/godot --headless --path . --export-release Web "$OUT/index.html"
cp web_assets/airship_arrival.mp4 "$OUT/airship_arrival.mp4"
cp web_assets/elena_duel.mp4 "$OUT/elena_duel.mp4"
cp web_assets/airship_crash.mp4 "$OUT/airship_crash.mp4"
ls -l "$OUT/index.pck" "$OUT/airship_arrival.mp4" "$OUT/elena_duel.mp4" "$OUT/airship_crash.mp4"
