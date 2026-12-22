# Outhouse Airlift — Hero Asset Manifest (Blender 5.3.1 + LocalTripo3D)

Drop finished `.glb` files into `assets/models/` and 4K PBR textures/HDRIs into `assets/textures/`.  
Every placeholder node in `scenes/homestead_main.tscn` is named to match the target `.glb` below for 1-for-1 replacement with zero code changes.

## 1. Hero 3D Meshes (`assets/models/`)

| File | Target Tris | Source Pipeline | Key Details & Sockets |
|---|---|---|---|
| `outhouse_hero.glb` | 8k–15k | LocalTripo3D → Blender 5.3.1 Cleanup/Retopo | Weathered cedar planks, slanted rusted tin roof, roof vent pipe, **actual open crescent-moon door cutout**, iron hinges, exterior wooden delivery ledge under the cutout. Separate door mesh (`DoorPivot`) so it rattles when panic > 55%. |
| `fpv_quadcopter.glb` | 5k–10k | LocalTripo3D / Blender | 5" carbon-fiber X-frame, brushed aluminum motor bells, 4 separate prop meshes (`PropFL/FR/RL/RR`), GoPro/O3 nose lens, underslung magnetic winch hook (`WinchAnchor`). |
| `cabin_porch.glb` | 12k–20k | Blender Kitbash + Poly Haven Wood PBR | Log/plank timber facade, wooden porch deck, steps, glowing tungsten wall sconce, rustic supply table. |
| `pine_douglas_fir_01.glb` | 4k–8k (LOD0) | Poly Haven / Blender Sapling | Alpha-masked pine needle branch cards (NOT cones/blobs!), gnarled bark trunk. Export 2–3 variations for `MultiMeshInstance3D` forest. |
| `metal_shed.glb` | 3k–6k | Blender + AmbientCG Corrugated Metal | Weathered galvanized garden shed (`ShedObstacle`) — triggers RF signal static when drone flies behind it. |
| `item_toilet_paper.glb` | 1.5k | LocalTripo3D / Blender | Softly sculpted 2-ply roll, textured cardboard core, slightly loose overhanging paper tail. |
| `item_plunger.glb` | 1.5k | LocalTripo3D / Blender | Matte red rubber bell cup + turned hardwood handle. |
| `item_phone_charger.glb` | 1.5k | Blender | Smartphone with emissive 1%-battery red icon + rugged power bank strapped together with USB cable. |
| `item_bug_spray.glb` | 1.5k | Blender | Pressurized aluminum aerosol canister with matte label and plastic nozzle cap. |
| `item_coffee_mug.glb` | 1.5k | Blender | Speckled camp enamel mug with dark glossy coffee surface (`roughness = 0.08`). |
| `bbq_grill.glb` | 3k–5k | Blender 5.3.1 (`tools/build_bbq_assets_blender.py`) | Offset barrel smoker with steel bands, glowing coals, grate bars, chimney stack, front oak shelf, temp dial, wheels. |
| `bbq_picnic_table.glb` | 2k–4k | Blender 5.3.1 (`tools/build_bbq_assets_blender.py`) | Weathered cedar plank picnic table, A-frame legs, benches, draped red-and-cream checkered tablecloth runner. |
| `bbq_cooler.glb` | 1k–2k | Blender 5.3.1 (`tools/build_bbq_assets_blender.py`) | Molded hard-sided blue cooler with white hinged lid, chrome front latches, rubber grip handles, drain plug. |
| `bbq_garden_gnome.glb` | 2k–3.5k | Blender 5.3.1 (`tools/build_bbq_assets_blender.py`) | Knockable lawn gnome: black boots, cobalt tunic, brass-buckle belt, sculpted white beard, rosy nose, tilted red hat. |
| `bbq_dog_barnaby.glb` | 2.5k–4.5k | Blender 5.3.1 (`tools/build_bbq_assets_blender.py`) | Golden retriever Barnaby: sculpted snout, floppy ears, red collar with brass ID tag, curved tail, 4 legs + paws. |
| `bbq_big_dave.glb` | 13k | Microsoft Rocketbox avatar and recordings (MIT, `assets/models/bbq_big_dave.LICENSE.txt`), changed by `tools/build_big_dave_walker.py` | Father-in-law Big Dave: a realistic, rigged man with a belly, red jumper, apron, navy cap, sunglasses and mustache. Clips `walk` and `idle`, played by `scripts/big_dave.gd`. |

## 2. Free 4K CC0 PBR Textures & HDRIs (`assets/textures/`)
Download free CC0 packs from **Poly Haven** (`polyhaven.com`) or **AmbientCG** (`ambientcg.com`) — zero cost, studio-grade photogrammetry:
- **HDRI Sky (Golden Hour):** `kloppenheim_06_puresky_4k.exr` or `kloofendal_48d_partly_cloudy_puresky_4k.exr` (Poly Haven)
- **HDRI Sky (Overcast Storm):** `overcast_soil_puresky_4k.exr` (Poly Haven)
- **Terrain Grass/Forest Floor:** `forest_leaves_02` + `brown_mud_leaves_01` (4K Albedo, NormalGL, Roughness, AO)
- **Dirt Trail:** `gravel_road` / `mud_cracked_dry_03` (4K PBR)
- **Weathered Wood Planks:** `weathered_brown_planks` (4K PBR)
- **Corrugated Rusted Tin:** `corrugated_iron_02` (4K PBR)

## 3. Blender 5.3.1 → Godot 4 Export Checklist
1. Apply all transforms (`Ctrl+A` → Scale & Rotation), face front toward `-Z`, pivot at base center (`Y = 0`).
2. Pack PBR textures (Albedo, Normal OpenGL `+Y`, ORM Roughness/Metallic/AO) into `.glb` (`glTF 2.0`, `Apply Modifiers`, `Tangents ON`).
3. Drop into `assets/models/` — Godot auto-imports with mipmaps and LODs.
