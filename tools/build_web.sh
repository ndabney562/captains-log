#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
OUT_DIR="$PROJECT_DIR/dist/web"

if [ ! -x "$GODOT_BIN" ]; then
  echo "Godot binary not found at $GODOT_BIN"
  exit 1
fi

mkdir -p "$OUT_DIR"
echo "Exporting Outhouse Airlift Web (HTML5 / WebGL2)..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Web" "$OUT_DIR/index.html"
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-pack "Web Phone" "$OUT_DIR/phone.pck"
python3 "$PROJECT_DIR/tools/finish_web_build.py" "$OUT_DIR"
echo "Web build ready at: $OUT_DIR/index.html"
