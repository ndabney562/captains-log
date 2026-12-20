#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
OUT_DIR="$PROJECT_DIR/dist/ios"
XCODE_PROJ="$OUT_DIR/OuthouseAirlift.xcodeproj"

if [ ! -x "$GODOT_BIN" ]; then
  echo "Godot binary not found at $GODOT_BIN"
  echo "Set GODOT_BIN=/path/to/Godot or install Godot 4.8 in /Applications/Godot.app"
  exit 1
fi

mkdir -p "$OUT_DIR"
echo "Exporting Outhouse Airlift iOS Xcode project..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "iOS" "$XCODE_PROJ"

echo ""
echo "iOS Xcode project ready at: $XCODE_PROJ"
echo "Opening in Xcode — select your iPhone and press Cmd+R to install & play!"
open "$XCODE_PROJ"
