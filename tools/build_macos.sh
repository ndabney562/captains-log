#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p dist

GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
if [ ! -x "$GODOT_BIN" ]; then
  echo "Godot binary not found at $GODOT_BIN. Set GODOT_BIN or install Godot.app in /Applications."
  exit 1
fi

echo "Exporting Outhouse Airlift.app (macOS Universal)..."
"$GODOT_BIN" --headless --export-release "macOS" "dist/Outhouse Airlift.app"
echo "Done: $(pwd)/dist/Outhouse Airlift.app"
