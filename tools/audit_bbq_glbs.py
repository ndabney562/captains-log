#!/usr/bin/env python3
"""
Fast read-only glTF 2.0 binary header & size audit for Captain's Log BBQ hero .glb props.
"""
import json, struct
from pathlib import Path

models_dir = Path("/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models")
files = sorted(models_dir.glob("bbq_*.glb"))
print(f"Auditing {len(files)} BBQ hero .glb files:")
total_kb = 0.0
for f in files:
    raw = f.read_bytes()
    magic, version, length = struct.unpack_from("<III", raw, 0)
    chunk_len, chunk_type = struct.unpack_from("<II", raw, 12)
    gltf = json.loads(raw[20:20 + chunk_len].decode("utf-8"))
    meshes = len(gltf.get("meshes", []))
    mats = len(gltf.get("materials", []))
    nodes = len(gltf.get("nodes", []))
    kb = len(raw) / 1024.0
    total_kb += kb
    assert magic == 0x46546C67 and version == 2, f"Bad GLB header: {f.name}"
    print(f"  OK  {f.name:24s}  {kb:6.1f} KB | glTF v{version} | meshes={meshes} mats={mats} nodes={nodes}")
print(f"Total BBQ hero bundle: {total_kb:.1f} KB (all valid glTF 2.0 binary)")
