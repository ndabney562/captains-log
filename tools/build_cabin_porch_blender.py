"""Build studio-grade PNW cabin porch architectural hero asset (cabin_porch.glb) in Blender 5.3.1.

Coordinate mapping (Blender Z-up -> glTF/Godot Y-up with export_yup=True):
  Godot (gx, gy, gz)  <=>  Blender (gx, -gz, gy)

Matches HomesteadWorldBuilder._build_porch_cabin_and_shed() exact footprint:
  - Deck:    center (0, 0.18, 1.5), size (12.2, 0.36, 4.6)
  - Steps:   front center x=0, z=-0.95 & -1.33, width 3.2
  - Posts:   x in [-5.8, -2.1, 2.1, 5.8], z=-0.65, height 3.4
  - Rails:   x in [-3.95, 3.95], z=-0.65, y=0.65..1.15 with balusters
  - Awning:  center (0, 3.88, 1.35), size (12.8, 0.14, 5.2), rot_x=0.16 rad
"""

import math
import os
import bpy


OUT_PATH = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/cabin_porch.glb"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba: tuple, roughness: float = 0.82, metallic: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def g2b(gx: float, gy: float, gz: float) -> tuple:
    """Convert Godot (x, y, z) to Blender (x, -z, y)."""
    return (gx, -gz, gy)


def add_box(name: str, g_pos: tuple, g_size: tuple, mat: bpy.types.Material,
            rot_x: float = 0.0, rot_y: float = 0.0, rot_z: float = 0.0, bevel: float = 0.012):
    # In Blender: sx = gx, sy = gz, sz = gy
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=g2b(*g_pos))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (g_size[0], g_size[2], g_size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler = (rot_x, rot_y, rot_z)
    if bevel > 0.0:
        mod = obj.modifiers.new(name="Bevel", type="BEVEL")
        mod.width = bevel
        mod.segments = 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    obj.data.materials.append(mat)
    return obj


def build_cabin_porch() -> None:
    clear_scene()

    cedar_deck = make_mat("CedarDeckPlanks", (0.36, 0.22, 0.13, 1.0), roughness=0.84, metallic=0.0)
    cedar_trim = make_mat("DarkTimberTrim", (0.17, 0.11, 0.075, 1.0), roughness=0.88, metallic=0.0)
    stone_pier = make_mat("RiverStonePier", (0.38, 0.37, 0.35, 1.0), roughness=0.92, metallic=0.0)
    tin_roof = make_mat("CorrugatedTinAwning", (0.36, 0.39, 0.41, 1.0), roughness=0.44, metallic=0.72)
    iron_bracket = make_mat("WroughtIron", (0.11, 0.12, 0.13, 1.0), roughness=0.40, metallic=0.85)

    # 1. Porch sub-frame & rim joists
    add_box("PorchSubFrame", (0.0, 0.12, 1.5), (12.0, 0.24, 4.4), cedar_trim, bevel=0.01)

    # 2. Individual cedar deck planks (14 planks running along X with slight plank gaps)
    num_planks = 14
    z_start = -0.75
    z_end = 3.75
    plank_depth = (z_end - z_start) / num_planks - 0.018
    for i in range(num_planks):
        pz = z_start + (i + 0.5) * ((z_end - z_start) / num_planks)
        add_box(f"DeckPlank_{i:02d}", (0.0, 0.31, pz), (12.22, 0.08, plank_depth), cedar_deck, bevel=0.008)

    # 3. Front porch steps (2 wide cedar treads + 3 side/center stringers)
    add_box("StepTread_Top", (0.0, 0.22, -0.95), (3.24, 0.10, 0.42), cedar_deck, bevel=0.01)
    add_box("StepTread_Bot", (0.0, 0.08, -1.33), (3.24, 0.10, 0.42), cedar_deck, bevel=0.01)
    for sx in (-1.52, 0.0, 1.52):
        add_box(f"StepStringer_{sx:.1f}", (sx, 0.11, -1.14), (0.12, 0.20, 0.82), cedar_trim, bevel=0.008)

    # 4. 4x4 chamfered timber porch posts + stone pier bases + iron brackets + knee braces
    post_xs = (-5.8, -2.1, 2.1, 5.8)
    for idx, px in enumerate(post_xs):
        add_box(f"StonePier_{idx}", (px, 0.22, -0.65), (0.34, 0.44, 0.34), stone_pier, bevel=0.025)
        add_box(f"PostBracket_{idx}", (px, 0.48, -0.65), (0.22, 0.12, 0.22), iron_bracket, bevel=0.006)
        add_box(f"PorchPost_{idx}", (px, 2.08, -0.65), (0.18, 3.32, 0.18), cedar_trim, bevel=0.014)
        # Decorative timber knee braces at top of post
        for side in (-1.0, 1.0):
            if (idx == 0 and side < 0) or (idx == 3 and side > 0):
                continue
            add_box(
                f"KneeBrace_{idx}_{int(side)}",
                (px + side * 0.28, 3.36, -0.65),
                (0.56, 0.10, 0.11),
                cedar_trim,
                rot_z=side * 0.72,
                bevel=0.008,
            )

    # 5. Header beam across front posts
    add_box("FrontHeaderBeam", (0.0, 3.68, -0.65), (12.2, 0.22, 0.22), cedar_trim, bevel=0.012)

    # 6. Left & right porch railings (top rail, bottom rail, and 9 vertical balusters per side)
    for s_idx, side_x in enumerate((-3.95, 3.95)):
        add_box(f"TopRail_{s_idx}", (side_x, 1.15, -0.65), (3.58, 0.08, 0.11), cedar_trim, bevel=0.01)
        add_box(f"BotRail_{s_idx}", (side_x, 0.58, -0.65), (3.58, 0.07, 0.09), cedar_trim, bevel=0.008)
        for b in range(9):
            bx = (side_x - 1.56) + b * (3.12 / 8.0)
            add_box(f"Baluster_{s_idx}_{b:02d}", (bx, 0.865, -0.65), (0.045, 0.54, 0.045), cedar_deck, bevel=0.005)

    # 7. Slanted corrugated tin porch awning + exposed timber rafters + fascia
    rot_x = 0.16  # matches Godot awning.rotation.x = 0.16
    add_box("AwningBaseDeck", (0.0, 3.88, 1.35), (12.8, 0.08, 5.2), tin_roof, rot_x=rot_x, bevel=0.006)
    # Corrugated ribs along awning
    num_ribs = 22
    for r in range(num_ribs):
        rx = -6.15 + r * (12.3 / (num_ribs - 1))
        add_box(f"TinRib_{r:02d}", (rx, 3.94, 1.35), (0.14, 0.045, 5.22), tin_roof, rot_x=rot_x, bevel=0.004)
    # Exposed porch rafters underneath awning
    for rf in range(9):
        rfx = -5.8 + rf * (11.6 / 8.0)
        add_box(f"Rafter_{rf:02d}", (rfx, 3.79, 1.35), (0.10, 0.14, 5.05), cedar_trim, rot_x=rot_x, bevel=0.006)

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED: {OUT_PATH} ({os.path.getsize(OUT_PATH)} bytes)")


if __name__ == "__main__":
    build_cabin_porch()
