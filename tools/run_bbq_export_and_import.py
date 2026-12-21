#!/usr/bin/env python3
import subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BLENDER = "/Applications/Blender 2.app/Contents/MacOS/Blender"
SCRIPT = str(ROOT / "tools" / "build_bbq_assets_blender.py")
GODOT = "/opt/homebrew/bin/godot"

print("[1/2] Exporting 5 v0.10.0 BBQ .glb hero props via Blender 5.3.1...", flush=True)
r1 = subprocess.run([BLENDER, "--background", "--python", SCRIPT], check=False)
if r1.returncode != 0:
    print(f"Blender failed rc={r1.returncode}", flush=True)
    sys.exit(r1.returncode)

glbs = sorted((ROOT / "assets" / "models").glob("bbq_*.glb"))
print(f"[check] {len(glbs)} bbq_*.glb files:", flush=True)
for g in glbs:
    print(f"  {g.name}: {g.stat().st_size:,} bytes", flush=True)

print("[2/2] Running Godot headless import check...", flush=True)
r2 = subprocess.run([GODOT, "--headless", "--path", str(ROOT), "--import", "--quit"], check=False)
print(f"Godot rc={r2.returncode}", flush=True)
sys.exit(r2.returncode)
