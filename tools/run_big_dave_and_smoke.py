#!/usr/bin/env python3
import subprocess, sys
from pathlib import Path

ROOT = Path("/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift")
BLENDER = "/Applications/Blender 2.app/Contents/MacOS/Blender"
SCRIPT = str(ROOT / "tools" / "build_big_dave_blender.py")
GODOT = "/opt/homebrew/bin/godot"

print("[1/3] Exporting bbq_big_dave.glb via Blender 5.3.1...", flush=True)
r1 = subprocess.run([BLENDER, "--background", "--python", SCRIPT], check=False)
if r1.returncode != 0:
    sys.exit(r1.returncode)

g = ROOT / "assets" / "models" / "bbq_big_dave.glb"
print(f"[check] {g.name}: {g.stat().st_size:,} bytes", flush=True)

print("[2/3] Running Godot 4.8 headless import...", flush=True)
r2 = subprocess.run([GODOT, "--headless", "--path", str(ROOT), "--import", "--quit"], check=False)
print(f"Import rc={r2.returncode}", flush=True)

print("[3/3] Running Godot 4.8 headless smoke load of homestead_main.tscn...", flush=True)
r3 = subprocess.run([GODOT, "--headless", "--path", str(ROOT), "res://scenes/homestead_main.tscn", "--quit"], check=False)
print(f"Smoke rc={r3.returncode}", flush=True)
sys.exit(r3.returncode if r3.returncode != 0 else r2.returncode)
