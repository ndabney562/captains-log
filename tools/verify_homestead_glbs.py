#!/usr/bin/env python3
"""Verify every GLB referenced by homestead_world_builder.gd exists, has a valid glTF 2.0 header, and boots cleanly in Godot 4.8 headless."""
import os
import re
import struct
import subprocess
import sys

REPO = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift"
BUILDER = os.path.join(REPO, "scripts", "homestead_world_builder.gd")
GODOT = "/opt/homebrew/bin/godot"


def main():
    text = open(BUILDER, encoding="utf-8").read()
    glbs = sorted(set(re.findall(r'res://(assets/models/[^"\']+\.glb)', text)))
    if not glbs:
        print("ERROR: No GLB references found in homestead_world_builder.gd")
        sys.exit(1)

    print(f"Checking {len(glbs)} hero GLBs referenced in homestead_world_builder.gd...")
    missing = []
    invalid = []
    total_bytes = 0
    for rel in glbs:
        full = os.path.join(REPO, rel)
        if not os.path.exists(full):
            missing.append(rel)
            continue
        size = os.path.getsize(full)
        total_bytes += size
        with open(full, "rb") as f:
            hdr = f.read(12)
        if len(hdr) < 12:
            invalid.append((rel, "header too short"))
            continue
        magic, ver, length = struct.unpack("<4sII", hdr)
        if magic != b"glTF" or ver != 2 or length != size:
            invalid.append((rel, f"magic={magic!r} ver={ver} len={length} actual={size}"))
        else:
            print(f"  ok   {rel} ({size:,} B)")

    if missing or invalid:
        if missing:
            print("MISSING GLBs:", missing)
        if invalid:
            print("INVALID GLBs:", invalid)
        sys.exit(1)

    print(f"ALL {len(glbs)} GLBs VALID ({total_bytes / (1024 * 1024):.2f} MiB total)")
    p = subprocess.run(
        [GODOT, "--headless", "--path", REPO, "res://scenes/homestead_main.tscn", "--quit-after", "10"],
        cwd=REPO,
        capture_output=True,
        text=True,
        timeout=180,
    )
    if p.stdout:
        print(p.stdout[-1200:])
    if p.stderr:
        print("STDERR:", p.stderr[-1200:])
    print(f"GODOT HEADLESS EXIT: {p.returncode}")
    sys.exit(p.returncode)


if __name__ == "__main__":
    main()
