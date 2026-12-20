#!/usr/bin/env python3
"""
Outhouse Airlift — Phase 2 Studio PBR & HDRI Fetcher (100% Free CC0 via Poly Haven API)
Downloads real 2K photogrammetry PBR texture sets (Diffuse, NormalGL, Roughness)
and 2K HDRI sky domes directly into assets/textures/.
"""
import json
import os
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEX_DIR = ROOT / "assets" / "textures"
TEX_DIR.mkdir(parents=True, exist_ok=True)

HEADERS = {"User-Agent": "OuthouseAirliftStudioPipeline/1.0"}

HDRIS = {
    "sky_golden_hour": "kloofendal_48d_partly_cloudy_puresky",
    "sky_storm": "overcast_soil_puresky",
}

TEXTURES = {
    "wood_planks": "weathered_brown_planks",
    "corrugated_metal": "corrugated_iron_02",
    "forest_ground": "forest_leaves_02",
    "dirt_trail": "gravel_road",
    "wet_mud": "brown_mud_03",
}

def fetch_json(url: str) -> dict:
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=25) as r:
        return json.loads(r.read().decode("utf-8"))

def download_file(url: str, dest: Path) -> None:
    if dest.exists() and dest.stat().st_size > 1024:
        print(f"  [skip] {dest.name} already exists")
        return
    print(f"  [get ] {dest.name} <- {url}")
    req = urllib.request.Request(url, headers=HEADERS)
    with urllib.request.urlopen(req, timeout=60) as r, open(dest, "wb") as f:
        while True:
            chunk = r.read(65536)
            if not chunk:
                break
            f.write(chunk)

def pick_res(res_dict: dict, preferred=("2k", "1k", "4k")):
    for r in preferred:
        if r in res_dict:
            return r, res_dict[r]
    k = next(iter(res_dict))
    return k, res_dict[k]

def main() -> int:
    print(f"Fetching CC0 Poly Haven HDRIs & PBR maps into {TEX_DIR} ...")
    ok_count = 0

    for local_name, asset_id in HDRIS.items():
        try:
            data = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
            hdr_node = data.get("hdri", {})
            _, res_obj = pick_res(hdr_node, ("2k", "1k"))
            fmt = "hdr" if "hdr" in res_obj else next(iter(res_obj))
            url = res_obj[fmt]["url"]
            download_file(url, TEX_DIR / f"{local_name}.{fmt}")
            ok_count += 1
        except Exception as e:
            print(f"  [warn] HDRI {asset_id} failed: {e}")

    for local_name, asset_id in TEXTURES.items():
        try:
            data = fetch_json(f"https://api.polyhaven.com/files/{asset_id}")
            out_sub = TEX_DIR / local_name
            out_sub.mkdir(parents=True, exist_ok=True)
            for map_key, out_suffix in (("Diffuse", "albedo"), ("nor_gl", "normal"), ("Rough", "roughness")):
                if map_key not in data:
                    continue
                _, res_obj = pick_res(data[map_key], ("2k", "1k"))
                fmt = "jpg" if "jpg" in res_obj else ("png" if "png" in res_obj else next(iter(res_obj)))
                url = res_obj[fmt]["url"]
                download_file(url, out_sub / f"{out_suffix}.{fmt}")
            ok_count += 1
        except Exception as e:
            print(f"  [warn] Texture {asset_id} failed: {e}")

    print(f"Done! {ok_count} Poly Haven CC0 asset packs ready in {TEX_DIR}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
