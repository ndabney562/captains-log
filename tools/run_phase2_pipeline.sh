#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
echo "=== Phase 2 Studio Asset Pipeline: Outhouse Airlift ==="

echo "[1/2] Fetching free CC0 2K/4K Poly Haven HDRIs & PBR textures..."
python3 "$ROOT/tools/fetch_cc0_pbr_assets.py"

BLENDER_BIN="/Applications/Blender.app/Contents/MacOS/Blender"
if [[ -x "$BLENDER_BIN" ]]; then
  echo "[2/2] Building beveled hero .glb models via Blender..."
  "$BLENDER_BIN" --background --python "$ROOT/tools/build_hero_assets_blender.py"
else
  echo "[2/2] Blender binary not found at $BLENDER_BIN — run build_hero_assets_blender.py with your Blender path."
fi

echo "=== Phase 2 Complete! Open project.godot in Godot 4 and press F5. ==="
