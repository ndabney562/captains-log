"""Run Blender 5.3.1 valley hawk body + wings GLB export, glTF header checks, Godot 4.8 import, and smoke test."""
import os
import struct
import subprocess
import sys

REPO = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift"
BLENDER = "/Applications/Blender 2.app/Contents/MacOS/Blender"
GODOT = "/opt/homebrew/bin/godot"
SCRIPT = os.path.join(REPO, "tools", "build_hawk_blender.py")
GLBS = [
    os.path.join(REPO, "assets", "models", "valley_hawk_body.glb"),
    os.path.join(REPO, "assets", "models", "valley_hawk_wing_l.glb"),
    os.path.join(REPO, "assets", "models", "valley_hawk_wing_r.glb"),
]


def run(cmd, cwd=REPO, timeout=180):
    print(f"\n>>> {' '.join(cmd)}")
    p = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=timeout)
    if p.stdout:
        print(p.stdout[-1500:])
    if p.stderr:
        print("STDERR:", p.stderr[-1500:])
    print(f"EXIT: {p.returncode}")
    return p.returncode


def main():
    rc = run([BLENDER, "--background", "--python", SCRIPT])
    if rc != 0:
        sys.exit(rc)

    for glb in GLBS:
        if not os.path.exists(glb):
            print(f"ERROR: {glb} not found!")
            sys.exit(1)
        with open(glb, "rb") as f:
            hdr = f.read(12)
        magic, ver, length = struct.unpack("<4sII", hdr)
        size = os.path.getsize(glb)
        print(f"GLB CHECK {os.path.basename(glb)}: magic={magic!r} ver={ver} len={length} actual={size}")
        if magic != b"glTF" or ver != 2 or length != size:
            print(f"ERROR: Invalid glTF 2.0 header for {glb}!")
            sys.exit(1)

    rc = run([GODOT, "--headless", "--path", REPO, "--import"])
    if rc != 0:
        sys.exit(rc)

    rc = run([GODOT, "--headless", "--path", REPO, "res://scenes/homestead_main.tscn", "--quit-after", "10"])
    sys.exit(rc)


if __name__ == "__main__":
    main()
