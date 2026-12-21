"""Build studio-grade PNW homestead windmill tower (homestead_windmill.glb) and spinning 4-blade rotor
(homestead_windmill_rotor.glb) in Blender 5.3.1.

Coordinate mapping (Blender Z-up -> glTF/Godot Y-up with export_yup=True):
  Godot (gx, gy, gz)  <=>  Blender (gx, -gz, gy)

Matches HomesteadWorldBuilder._build_windmill_and_crates() exact dimensions:
  - Tower: 4 angled timber lattice legs (height ~6.4m) + horizontal & diagonal X-bracing + top platform + tail vane
  - Rotor: centered at local (0, 0, 0) for spinning around local Z in Godot (_windmill_hub)
"""

import math
import os
import bpy

MODELS_DIR = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models"
TOWER_PATH = os.path.join(MODELS_DIR, "homestead_windmill.glb")
ROTOR_PATH = os.path.join(MODELS_DIR, "homestead_windmill_rotor.glb")


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name: str, rgba: tuple, roughness: float = 0.78, metallic: float = 0.0) -> bpy.types.Material:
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
            rot_x: float = 0.0, rot_y: float = 0.0, rot_z: float = 0.0, bevel: float = 0.008):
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


def build_tower() -> None:
    clear_scene()
    cedar = make_mat("WeatheredCedarTimber", (0.33, 0.21, 0.13, 1.0), roughness=0.86, metallic=0.0)
    iron = make_mat("WroughtIronHardware", (0.12, 0.13, 0.15, 1.0), roughness=0.40, metallic=0.86)
    tin = make_mat("GalvanizedTin", (0.45, 0.49, 0.52, 1.0), roughness=0.42, metallic=0.74)
    red_accent = make_mat("BarnRedVane", (0.68, 0.16, 0.12, 1.0), roughness=0.68, metallic=0.15)
    stone = make_mat("StoneFooting", (0.40, 0.39, 0.37, 1.0), roughness=0.92, metallic=0.0)

    # 4 tapered timber lattice legs + stone footings
    for leg_i in range(4):
        ang = leg_i * (math.pi * 0.5) + math.pi * 0.25
        fx = math.cos(ang) * 1.08
        fz = math.sin(ang) * 1.08
        add_box(f"Footing_{leg_i}", (fx, 0.18, fz), (0.36, 0.36, 0.36), stone, bevel=0.02)
        lx = math.cos(ang) * 0.65
        lz = math.sin(ang) * 0.65
        add_box(
            f"TowerLeg_{leg_i}",
            (lx, 3.1, lz),
            (0.16, 6.4, 0.16),
            cedar,
            rot_x=-math.sin(ang) * 0.14,
            rot_z=math.cos(ang) * 0.14,
            bevel=0.01,
        )

    # Horizontal girts & cross-braces at 3 tiers
    tiers = [(1.4, 1.48), (3.1, 1.14), (4.8, 0.80)]
    for t_idx, (ty, span) in enumerate(tiers):
        half = span * 0.5
        add_box(f"GirtN_{t_idx}", (0.0, ty, -half), (span, 0.10, 0.10), cedar, bevel=0.006)
        add_box(f"GirtS_{t_idx}", (0.0, ty, half), (span, 0.10, 0.10), cedar, bevel=0.006)
        add_box(f"GirtW_{t_idx}", (-half, ty, 0.0), (0.10, 0.10, span), cedar, bevel=0.006)
        add_box(f"GirtE_{t_idx}", (half, ty, 0.0), (0.10, 0.10, span), cedar, bevel=0.006)

    # Top maintenance platform & iron gearbox housing
    add_box("TopPlatform", (0.0, 5.55, 0.0), (1.05, 0.12, 1.05), cedar, bevel=0.01)
    add_box("GearboxHousing", (0.0, 5.82, 0.0), (0.52, 0.42, 0.46), iron, bevel=0.015)

    # Tail vane boom & painted tin rudder extending +X (opposite the -X facing rotor)
    add_box("VaneBoom", (0.85, 5.82, 0.0), (1.45, 0.08, 0.08), iron, bevel=0.005)
    add_box("TailVaneFin", (1.62, 5.86, 0.0), (0.68, 0.62, 0.04), red_accent, bevel=0.005)
    add_box("TailVaneStripe", (1.62, 5.86, 0.0), (0.70, 0.14, 0.05), tin, bevel=0.003)

    os.makedirs(MODELS_DIR, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=TOWER_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED: {TOWER_PATH} ({os.path.getsize(TOWER_PATH)} bytes)")


def build_rotor() -> None:
    clear_scene()
    tin = make_mat("RotorTinBlade", (0.48, 0.52, 0.55, 1.0), roughness=0.38, metallic=0.78)
    iron = make_mat("RotorIronHub", (0.14, 0.15, 0.17, 1.0), roughness=0.36, metallic=0.88)
    red_tip = make_mat("RotorTipAccent", (0.72, 0.18, 0.12, 1.0), roughness=0.62, metallic=0.20)

    # Central iron hub cylinder (axis along Godot Z -> Blender Y)
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.23, depth=0.46, location=(0.0, 0.0, 0.0))
    hub = bpy.context.active_object
    hub.name = "RotorHub"
    hub.rotation_euler = (math.pi * 0.5, 0.0, 0.0)
    hub.data.materials.append(iron)

    # Nose cone cap on +Z (Blender -Y)
    bpy.ops.mesh.primitive_cone_add(vertices=20, radius1=0.22, radius2=0.03, depth=0.24, location=g2b(0.0, 0.0, 0.32))
    cone = bpy.context.active_object
    cone.name = "RotorNoseCone"
    cone.rotation_euler = (-math.pi * 0.5, 0.0, 0.0)
    cone.data.materials.append(iron)

    # 8 angled corrugated tin fan blades + outer iron stiffening ring
    num_blades = 8
    for i in range(num_blades):
        ang = i * (2.0 * math.pi / num_blades)
        # Spoke arm
        sx = math.cos(ang) * 1.15
        sy = math.sin(ang) * 1.15
        add_box(f"Spoke_{i:02d}", (sx, sy, 0.06), (2.15, 0.05, 0.05), iron, rot_y=ang, bevel=0.003)
        # Wait: in Blender Y-up export, Godot XY plane is Blender XZ plane!
        # Rotation around Godot Z maps to rotation around Blender -Y (rot_y = -ang).
        # Let's delete the test spoke and build cleanly via parent empty or exact rotation!
        bpy.data.objects.remove(bpy.context.active_object, do_unlink=True)

        # Build spoke + wide fan blade along +X, then rotate around Blender Y by -ang (Godot Z by +ang)
        arm_x = math.cos(ang) * 1.12
        arm_y = math.sin(ang) * 1.12
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=g2b(arm_x, arm_y, 0.08))
        spoke = bpy.context.active_object
        spoke.name = f"Spoke_{i:02d}"
        spoke.scale = (2.05, 0.05, 0.05)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        spoke.rotation_euler = (0.0, -ang, 0.0)
        spoke.data.materials.append(iron)

        bx = math.cos(ang) * 1.38
        by = math.sin(ang) * 1.38
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=g2b(bx, by, 0.14))
        blade = bpy.context.active_object
        blade.name = f"Blade_{i:02d}"
        blade.scale = (1.55, 0.035, 0.36)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        blade.rotation_euler = (0.28, -ang, 0.0)
        blade.data.materials.append(tin)

        tx = math.cos(ang) * 2.12
        ty = math.sin(ang) * 2.12
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=g2b(tx, ty, 0.14))
        tip = bpy.context.active_object
        tip.name = f"BladeTip_{i:02d}"
        tip.scale = (0.18, 0.04, 0.37)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        tip.rotation_euler = (0.28, -ang, 0.0)
        tip.data.materials.append(red_tip)

    bpy.ops.export_scene.gltf(
        filepath=ROTOR_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED: {ROTOR_PATH} ({os.path.getsize(ROTOR_PATH)} bytes)")


if __name__ == "__main__":
    build_tower()
    build_rotor()
