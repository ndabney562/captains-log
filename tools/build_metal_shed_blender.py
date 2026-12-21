"""Build studio-grade PNW corrugated metal homestead shed (metal_shed.glb) in Blender 5.3.1.

Coordinate mapping (Blender Z-up -> glTF/Godot Y-up with export_yup=True):
  Godot (gx, gy, gz)  <=>  Blender (gx, -gz, gy)

Local origin is ground center (0, 0, 0); spawned in Godot at (-10.0, 0.0, -22.0).
Matches MetalShed collider (4.6 x 2.9 x 5.4) + pitched roof + east-facing (+X) barn door.
"""

import math
import os
import bpy

OUT_PATH = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/metal_shed.glb"


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba: tuple, roughness: float = 0.75, metallic: float = 0.0) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat


def g2b(gx: float, gy: float, gz: float) -> tuple:
    return (gx, -gz, gy)


def add_box(name: str, g_pos: tuple, g_size: tuple, mat: bpy.types.Material,
            rot_x: float = 0.0, rot_y: float = 0.0, rot_z: float = 0.0, bevel: float = 0.01):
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


def build_metal_shed() -> None:
    clear_scene()

    galv_wall = make_mat("GalvanizedTinWall", (0.42, 0.46, 0.48, 1.0), roughness=0.46, metallic=0.68)
    tin_roof = make_mat("CorrugatedTinRoof", (0.31, 0.35, 0.38, 1.0), roughness=0.40, metallic=0.76)
    cedar_door = make_mat("CedarBarnDoor", (0.34, 0.21, 0.12, 1.0), roughness=0.86, metallic=0.0)
    dark_trim = make_mat("DarkTimberTrim", (0.16, 0.10, 0.07, 1.0), roughness=0.88, metallic=0.0)
    concrete = make_mat("ConcreteSlab", (0.44, 0.43, 0.41, 1.0), roughness=0.92, metallic=0.0)
    iron = make_mat("WroughtIronHardware", (0.10, 0.11, 0.12, 1.0), roughness=0.38, metallic=0.88)

    # 1. Concrete foundation plinth
    add_box("ConcreteSlab", (0.0, 0.07, 0.0), (4.82, 0.14, 5.62), concrete, bevel=0.015)

    # 2. Main corrugated shed body (4.6 x 2.86 x 5.4)
    add_box("ShedCoreWalls", (0.0, 1.50, 0.0), (4.56, 2.76, 5.36), galv_wall, bevel=0.008)

    # Corrugated vertical ribs on east/west (+X/-X) and north/south (+Z/-Z) walls
    for z_idx in range(13):
        rz = -2.45 + z_idx * (4.90 / 12.0)
        add_box(f"WestRib_{z_idx:02d}", (-2.30, 1.50, rz), (0.04, 2.72, 0.11), galv_wall, bevel=0.003)
        if abs(rz) > 1.15:  # leave space for east barn door
            add_box(f"EastRib_{z_idx:02d}", (2.30, 1.50, rz), (0.04, 2.72, 0.11), galv_wall, bevel=0.003)
    for x_idx in range(11):
        rx = -2.05 + x_idx * (4.10 / 10.0)
        add_box(f"NorthRib_{x_idx:02d}", (rx, 1.50, -2.70), (0.11, 2.72, 0.04), galv_wall, bevel=0.003)
        add_box(f"SouthRib_{x_idx:02d}", (rx, 1.50, 2.70), (0.11, 2.72, 0.04), galv_wall, bevel=0.003)

    # 3. 4 heavy timber corner trim posts + top wall fascia
    for cx in (-2.31, 2.31):
        for cz in (-2.71, 2.71):
            add_box(f"CornerPost_{cx:.0f}_{cz:.0f}", (cx, 1.52, cz), (0.14, 2.84, 0.14), dark_trim, bevel=0.01)

    # 4. Framed Cedar Barn Door on +X wall (facing yard/trail) with Z-bracing + iron hinges
    add_box("DoorFrameTop", (2.34, 2.34, 0.0), (0.12, 0.12, 2.26), dark_trim, bevel=0.008)
    add_box("DoorFrameL", (2.34, 1.24, -1.07), (0.12, 2.24, 0.12), dark_trim, bevel=0.008)
    add_box("DoorFrameR", (2.34, 1.24, 1.07), (0.12, 2.24, 0.12), dark_trim, bevel=0.008)
    add_box("DoorPanel", (2.33, 1.21, 0.0), (0.09, 2.16, 2.02), cedar_door, bevel=0.008)
    # Cross & Z-bracing on barn door
    add_box("DoorBraceTop", (2.39, 2.12, 0.0), (0.04, 0.14, 1.94), dark_trim, bevel=0.004)
    add_box("DoorBraceMid", (2.39, 1.21, 0.0), (0.04, 0.14, 1.94), dark_trim, bevel=0.004)
    add_box("DoorBraceBot", (2.39, 0.30, 0.0), (0.04, 0.14, 1.94), dark_trim, bevel=0.004)
    add_box("DoorDiag", (2.39, 1.21, 0.0), (0.035, 0.12, 2.25), dark_trim, rot_x=0.72, bevel=0.004)
    # Wrought-iron strap hinges & latch handle
    for hy in (0.52, 1.90):
        add_box(f"IronHinge_{hy:.1f}", (2.41, hy, -0.78), (0.03, 0.09, 0.56), iron, bevel=0.003)
    add_box("IronLatch", (2.42, 1.18, 0.84), (0.06, 0.24, 0.06), iron, bevel=0.004)

    # 5. Pitched Gable Tin Roof (two sloped planes + ridge cap + gable triangles/trim)
    slope_angle = 0.44  # ~25 deg pitch
    slope_w = 2.95
    roof_len = 6.08
    # Left (-X) roof slope (tilts down toward -X, so rot_z = +slope_angle in Blender)
    add_box("RoofSlopeWest", (-1.32, 3.46, 0.0), (slope_w, 0.10, roof_len), tin_roof, rot_z=slope_angle, bevel=0.006)
    # Right (+X) roof slope
    add_box("RoofSlopeEast", (1.32, 3.46, 0.0), (slope_w, 0.10, roof_len), tin_roof, rot_z=-slope_angle, bevel=0.006)
    # Ridge cap along Z
    add_box("RoofRidgeCap", (0.0, 4.14, 0.0), (0.28, 0.12, roof_len + 0.06), dark_trim, bevel=0.01)
    # Gable filler beams at North/South ends
    for gz_end in (-2.66, 2.66):
        add_box(f"GableBeamLow_{gz_end:.0f}", (0.0, 3.12, gz_end), (3.85, 0.44, 0.12), galv_wall, bevel=0.005)
        add_box(f"GableBeamMid_{gz_end:.0f}", (0.0, 3.55, gz_end), (2.25, 0.44, 0.12), galv_wall, bevel=0.005)
        add_box(f"GableBeamTop_{gz_end:.0f}", (0.0, 3.90, gz_end), (0.95, 0.32, 0.12), galv_wall, bevel=0.005)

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
    build_metal_shed()
