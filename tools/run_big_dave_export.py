#!/usr/bin/env python3
import subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BLENDER = "/Applications/Blender 2.app/Contents/MacOS/Blender"
SCRIPT = str(ROOT / "tools" / "build_big_dave_blender.py")
GODOT = "/opt/homebrew/bin/godot"

print("[1/2] Exporting bbq_big_dave.glb via Blender 5.3.1...", flush=True)
r1 = subprocess.run([BLENDER, "--background", "--python", SCRIPT], check=False)
if r1.returncode != 0:
    sys.exit(r1.returncode)

g = ROOT / "assets" / "models" / "bbq_big_dave.glb"
print(f"[check] {g.name}: {g.stat().st_size:,} bytes", flush=True)

print("[2/2] Running Godot headless import check...", flush=True)
r2 = subprocess.run([GODOT, "--headless", "--path", str(ROOT), "--import", "--quit"], check=False)
print(f"Godot rc={r2.returncode}", flush=True)
sys.exit(r2.returncode)
