"""Build Studio Blender 5.3.1 hero homestead_chimney.glb (0.85x2.2x0.85m river-stone masonry chimney with slate cap & terracotta flue)."""
import math
import os
import random
import sys
from pathlib import Path
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pbr_png_helper as tex

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/homestead_chimney.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def add_stone(name, loc, scale, rot_z, mat):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=(0.0, 0.0, rot_z))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.022
    bev.segments = 2
    bpy.ops.object.modifier_apply(modifier=bev.name)
    obj.data.materials.append(mat)
    return obj


def main():
    clear_scene()
    rng = random.Random(42)

    mortar_mat = tex.make_stone_mat("MortarCore", (0.34, 0.33, 0.31), size=128, roughness=0.95, moss=0.06, seed=501)
    stone_mats = [
        tex.make_stone_mat("RiverStoneA", (0.42, 0.40, 0.38), size=128, roughness=0.88, moss=0.14, seed=509),
        tex.make_stone_mat("RiverStoneB", (0.33, 0.34, 0.36), size=128, roughness=0.86, moss=0.10, seed=521),
        tex.make_stone_mat("RiverStoneC", (0.46, 0.41, 0.34), size=128, roughness=0.90, moss=0.12, seed=523),
    ]
    slate_mat = tex.make_stone_mat("SlateCap", (0.20, 0.21, 0.23), size=128, roughness=0.78, moss=0.05, seed=541)
    flue_mat = tex.make_ceramic_mat("TerracottaFlue", (0.48, 0.24, 0.16), size=128, roughness=0.85, weather=0.22, seed=547)
    iron_mat = tex.make_metal_mat("RainCapIron", (0.14, 0.14, 0.15), size=128, roughness=0.62, metallic=0.82, rust=0.16, seed=557)

    # 1. Recessed mortar core centered at (0,0,0), spanning z=-1.10..+0.96
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, -0.07))
    core = bpy.context.active_object
    core.name = "MortarCore"
    core.scale = (0.78, 0.78, 2.06)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    core.data.materials.append(mortar_mat)

    # 2. Staggered courses of beveled river-stone masonry blocks on all 4 faces
    rows = 9
    row_h = 2.02 / rows
    for r in range(rows):
        z = -1.08 + (r + 0.5) * row_h
        offset = 0.12 if (r % 2 == 1) else -0.12
        for side in range(4):
            for col in (-0.24, 0.02, 0.26):
                u = max(-0.34, min(0.34, col + offset * 0.35 + rng.uniform(-0.02, 0.02)))
                bw = rng.uniform(0.22, 0.29)
                bh = row_h * rng.uniform(0.84, 0.94)
                bd = rng.uniform(0.08, 0.13)
                if side == 0:
                    loc, sc = (u, 0.40, z), (bw, bd, bh)
                elif side == 1:
                    loc, sc = (u, -0.40, z), (bw, bd, bh)
                elif side == 2:
                    loc, sc = (0.40, u, z), (bd, bw, bh)
                else:
                    loc, sc = (-0.40, u, z), (bd, bw, bh)
                add_stone(f"Stone_{r}_{side}_{int((col+1)*10)}", loc, sc, rng.uniform(-0.03, 0.03), rng.choice(stone_mats))

    # 3. Overhanging beveled slate crown cap
    add_stone("SlateCrown", (0.0, 0.0, 0.99), (0.98, 0.98, 0.11), 0.0, slate_mat)

    # 4. Terracotta flue liner collar
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.22, depth=0.28, location=(0.0, 0.0, 1.14))
    flue = bpy.context.active_object
    flue.name = "TerracottaFlue"
    flue.data.materials.append(flue_mat)

    # 5. Four wrought-iron rain-cap legs + pitched metal rain hood
    for sx in (-0.18, 0.18):
        for sy in (-0.18, 0.18):
            bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.014, depth=0.20, location=(sx, sy, 1.24))
            leg = bpy.context.active_object
            leg.name = f"CapLeg_{sx}_{sy}"
            leg.data.materials.append(iron_mat)

    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.38, radius2=0.02, depth=0.14, location=(0.0, 0.0, 1.38), rotation=(0.0, 0.0, math.radians(45.0)))
    hood = bpy.context.active_object
    hood.name = "RainCapHood"
    hood.data.materials.append(iron_mat)

    for obj in bpy.data.objects:
        if obj.type == "MESH":
            for poly in obj.data.polygons:
                poly.use_smooth = True

    tex.apply_box_uvs_all(scale=1.2)
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_yup=True,
    )
    print(f"Exported {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


if __name__ == "__main__":
    main()
