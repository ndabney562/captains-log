#!/usr/bin/env python3
"""
Outhouse Airlift — Phase 2 Headless Blender 5.3.1 Hero Asset Generator
Run via:
  /Applications/Blender.app/Contents/MacOS/Blender --background --python ~/AI.Stuff/Apps/Outhouse.Airlift/tools/build_hero_assets_blender.py

Generates UV-unwrapped, beveled, multi-part studio hero .glb meshes into assets/models/:
  - outhouse_hero.glb (individual weathered planks, tin roof ribs, roof vent pipe,
                       real boolean-cut crescent moon door, iron strap hinges, delivery ledge)
  - fpv_quadcopter.glb (5" carbon X-frame, standoffs, motor bells, 4 props, camera housing)
  - item_toilet_paper.glb, item_plunger.glb, item_phone_charger.glb,
    item_bug_spray.glb, item_coffee_mug.glb
"""
import math
import traceback
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "models"
OUT_DIR.mkdir(parents=True, exist_ok=True)

def clear_scene():
    # Clear objects/meshes/materials WITHOUT unloading Blender 5.x glTF exporter addon
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for collection in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras):
        for block in list(collection):
            if block.users == 0:
                collection.remove(block)

def make_pbr_mat(name, base_color, roughness=0.7, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
    return mat

def add_bevel(obj, width=0.008, segments=2):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"

def export_glb(filename: str):
    out_path = str(OUT_DIR / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"[exported] {out_path}", flush=True)

def build_outhouse_hero():
    clear_scene()
    wood_mat = make_pbr_mat("WeatheredCedar", (0.28, 0.21, 0.14), roughness=0.88)
    trim_mat = make_pbr_mat("DarkTimber", (0.17, 0.12, 0.08), roughness=0.90)
    tin_mat = make_pbr_mat("CorrugatedTin", (0.36, 0.39, 0.41), roughness=0.45, metallic=0.72)
    iron_mat = make_pbr_mat("ForgedIron", (0.09, 0.10, 0.11), roughness=0.42, metallic=0.88)

    # Base deck planks
    for i in range(9):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(-1.04 + i * 0.26, 0.12, 0.15), scale=(0.24, 0.16, 2.75))
        o = bpy.context.active_object
        o.data.materials.append(trim_mat)
        add_bevel(o, 0.006, 2)

    # Individual vertical plank walls (Back, Left, Right)
    def plank_wall(start_pos, count, step_vec, size_vec):
        for i in range(count):
            pos = (start_pos[0] + step_vec[0] * i, start_pos[1] + step_vec[1] * i, start_pos[2] + step_vec[2] * i)
            bpy.ops.mesh.primitive_cube_add(size=1, location=pos, scale=size_vec)
            o = bpy.context.active_object
            o.rotation_euler[2] = ((i % 3) - 1) * 0.004
            o.data.materials.append(wood_mat)
            add_bevel(o, 0.005, 1)

    plank_wall((-0.96, 1.55, -0.96), 9, (0.24, 0, 0), (0.225, 2.8, 0.08))
    plank_wall((-1.02, 1.55, -0.86), 8, (0, 0, 0.24), (0.08, 2.8, 0.225))
    plank_wall((1.02, 1.55, -0.86), 8, (0, 0, 0.24), (0.08, 2.8, 0.225))

    # Corner structural posts
    for px, pz in ((-1.02, -0.96), (1.02, -0.96), (-1.02, 0.96), (1.02, 0.96)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(px, 1.55, pz), scale=(0.14, 2.9, 0.14))
        p = bpy.context.active_object
        p.data.materials.append(trim_mat)
        add_bevel(p, 0.006, 2)

    # Front Door with true Boolean-cut Crescent Moon Vent
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0.0, 1.48, 0.98), scale=(1.62, 2.58, 0.09))
    door = bpy.context.active_object
    door.name = "OuthouseDoor"
    door.data.materials.append(wood_mat)
    add_bevel(door, 0.006, 2)

    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.26, depth=0.35, location=(0.0, 2.06, 0.98), rotation=(math.pi / 2, 0, 0))
    c_out = bpy.context.active_object
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.22, depth=0.45, location=(0.11, 2.08, 0.98), rotation=(math.pi / 2, 0, 0))
    c_in = bpy.context.active_object
    b_sub = c_out.modifiers.new(name="CrescentSub", type="BOOLEAN")
    b_sub.operation = "DIFFERENCE"
    b_sub.object = c_in
    bpy.ops.object.select_all(action="DESELECT")
    c_out.select_set(True)
    bpy.context.view_layer.objects.active = c_out
    bpy.ops.object.modifier_apply(modifier="CrescentSub")
    bpy.data.objects.remove(c_in, do_unlink=True)

    b_door = door.modifiers.new(name="MoonCutout", type="BOOLEAN")
    b_door.operation = "DIFFERENCE"
    b_door.object = c_out
    bpy.ops.object.select_all(action="DESELECT")
    door.select_set(True)
    bpy.context.view_layer.objects.active = door
    bpy.ops.object.modifier_apply(modifier="MoonCutout")
    bpy.data.objects.remove(c_out, do_unlink=True)

    # Iron strap hinges & latch handle
    for hy in (0.75, 2.15):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(-0.62, hy, 1.04), scale=(0.34, 0.07, 0.02))
        bpy.context.active_object.data.materials.append(iron_mat)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0.66, 1.38, 1.05), scale=(0.05, 0.22, 0.06))
    bpy.context.active_object.data.materials.append(iron_mat)

    # Exterior wooden delivery ledge right under the crescent moon
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0.0, 1.24, 1.32), scale=(1.45, 0.09, 0.62))
    ledge = bpy.context.active_object
    ledge.data.materials.append(trim_mat)
    add_bevel(ledge, 0.008, 2)

    # Ribbed corrugated slanted tin roof
    for i in range(13):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(-1.26 + i * 0.21, 3.08, 0.05), scale=(0.18, 0.07, 2.95), rotation=(0.17, 0, 0))
        r = bpy.context.active_object
        r.data.materials.append(tin_mat)
        add_bevel(r, 0.008, 2)

    # Metal roof vent pipe + rain cap
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.085, depth=1.25, location=(-0.62, 3.48, -0.58))
    bpy.context.active_object.data.materials.append(iron_mat)
    bpy.ops.mesh.primitive_cone_add(vertices=18, radius1=0.17, radius2=0.01, depth=0.14, location=(-0.62, 4.16, -0.58))
    bpy.context.active_object.data.materials.append(iron_mat)

    export_glb("outhouse_hero.glb")

def build_fpv_quadcopter():
    clear_scene()
    carbon = make_pbr_mat("CarbonFiber", (0.06, 0.07, 0.08), roughness=0.28, metallic=0.65)
    orange = make_pbr_mat("AnodizedOrange", (0.85, 0.28, 0.06), roughness=0.25, metallic=0.80)
    copper = make_pbr_mat("MotorCopper", (0.72, 0.36, 0.16), roughness=0.30, metallic=0.92)
    glass = make_pbr_mat("LensGlass", (0.03, 0.05, 0.08), roughness=0.05, metallic=0.90)

    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.0, 0), scale=(0.18, 0.018, 0.30))
    add_bevel(bpy.context.active_object, 0.004, 2)
    bpy.context.active_object.data.materials.append(carbon)

    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.06, 0.01), scale=(0.16, 0.014, 0.26))
    add_bevel(bpy.context.active_object, 0.004, 2)
    bpy.context.active_object.data.materials.append(carbon)

    for sx, sz in ((-0.06, -0.10), (0.06, -0.10), (-0.06, 0.10), (0.06, 0.10)):
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.009, depth=0.06, location=(sx, 0.03, sz))
        bpy.context.active_object.data.materials.append(orange)

    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.09, -0.12), scale=(0.08, 0.055, 0.05), rotation=(0.24, 0, 0))
    add_bevel(bpy.context.active_object, 0.005, 2)
    bpy.context.active_object.data.materials.append(carbon)
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.02, depth=0.025, location=(0, 0.094, -0.145), rotation=(math.pi / 2 + 0.24, 0, 0))
    bpy.context.active_object.data.materials.append(glass)

    for name, (ax, az) in (("FL", (-0.22, -0.22)), ("FR", (0.22, -0.22)), ("RL", (-0.22, 0.22)), ("RR", (0.22, 0.22))):
        ang = math.atan2(ax, az)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(ax * 0.52, 0.0, az * 0.52), scale=(0.034, 0.014, 0.34), rotation=(0, ang, 0))
        bpy.context.active_object.data.materials.append(carbon)
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.028, depth=0.032, location=(ax, 0.024, az))
        bpy.context.active_object.data.materials.append(copper)
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.030, depth=0.014, location=(ax, 0.044, az))
        bpy.context.active_object.data.materials.append(orange)
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.14, depth=0.005, location=(ax, 0.056, az))
        prop = bpy.context.active_object
        prop.name = f"Prop{name}"
        prop.data.materials.append(carbon)

    export_glb("fpv_quadcopter.glb")

def build_supply_props():
    clear_scene()
    paper = make_pbr_mat("Paper2Ply", (0.95, 0.94, 0.91), roughness=0.92)
    cardboard = make_pbr_mat("Cardboard", (0.48, 0.34, 0.21), roughness=0.90)
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.115, depth=0.20, location=(0, 0.10, 0))
    roll = bpy.context.active_object
    add_bevel(roll, 0.008, 3)
    roll.data.materials.append(paper)
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.04, depth=0.206, location=(0, 0.10, 0))
    bpy.context.active_object.data.materials.append(cardboard)
    export_glb("item_toilet_paper.glb")

    clear_scene()
    rubber = make_pbr_mat("RedRubber", (0.68, 0.12, 0.10), roughness=0.45)
    handle_wood = make_pbr_mat("Hardwood", (0.65, 0.46, 0.26), roughness=0.72)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=0.13, location=(0, 0.08, 0))
    cup = bpy.context.active_object
    cup.scale = (1.0, 0.72, 1.0)
    cup.data.materials.append(rubber)
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.022, depth=0.60, location=(0, 0.42, 0))
    bpy.context.active_object.data.materials.append(handle_wood)
    export_glb("item_plunger.glb")

    clear_scene()
    body = make_pbr_mat("AnodizedSlate", (0.09, 0.11, 0.14), roughness=0.30, metallic=0.75)
    screen = make_pbr_mat("PhoneScreen", (0.12, 0.55, 0.85), roughness=0.08, metallic=0.20)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.025, 0), scale=(0.18, 0.04, 0.11))
    add_bevel(bpy.context.active_object, 0.005, 2)
    bpy.context.active_object.data.materials.append(body)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.056, 0), scale=(0.16, 0.014, 0.085))
    add_bevel(bpy.context.active_object, 0.003, 2)
    bpy.context.active_object.data.materials.append(screen)
    export_glb("item_phone_charger.glb")

    clear_scene()
    green = make_pbr_mat("DeetGreen", (0.12, 0.42, 0.16), roughness=0.32, metallic=0.50)
    cap = make_pbr_mat("CapOrange", (0.90, 0.42, 0.05), roughness=0.38)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.068, depth=0.28, location=(0, 0.14, 0))
    add_bevel(bpy.context.active_object, 0.006, 2)
    bpy.context.active_object.data.materials.append(green)
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.058, depth=0.07, location=(0, 0.31, 0))
    bpy.context.active_object.data.materials.append(cap)
    export_glb("item_bug_spray.glb")

    clear_scene()
    ceramic = make_pbr_mat("CampEnamel", (0.88, 0.84, 0.76), roughness=0.18)
    coffee = make_pbr_mat("BlackCoffee", (0.11, 0.05, 0.02), roughness=0.06)
    bpy.ops.mesh.primitive_cylinder_add(vertices=28, radius=0.085, depth=0.18, location=(0, 0.09, 0))
    add_bevel(bpy.context.active_object, 0.006, 2)
    bpy.context.active_object.data.materials.append(ceramic)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.076, depth=0.01, location=(0, 0.178, 0))
    bpy.context.active_object.data.materials.append(coffee)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.055, minor_radius=0.013, location=(0.085, 0.09, 0), rotation=(math.pi / 2, 0, 0))
    bpy.context.active_object.data.materials.append(ceramic)
    export_glb("item_coffee_mug.glb")

if __name__ == "__main__":
    try:
        build_outhouse_hero()
        build_fpv_quadcopter()
        build_supply_props()
        print("All 7 Phase 2 Blender hero .glb assets exported cleanly!", flush=True)
    except Exception:
        traceback.print_exc()
        raise
