#!/usr/bin/env python3
"""
Outhouse Airlift (Captain's Log) — v0.10.0 Headless Blender 5.3.1 BBQ Hero Asset Generator
Run via:
  "/Applications/Blender 2.app/Contents/MacOS/Blender" --background --python \
    /Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/tools/build_bbq_assets_blender.py

Exports 5 beveled, multi-part, PBR-shaded hero .glb props into assets/models/:
  - bbq_grill.glb         (offset barrel smoker with lid, grate, chimney, wooden shelf, glowing coals, wheels)
  - bbq_picnic_table.glb  (weathered cedar plank picnic table, A-frame legs, benches, checkered runner)
  - bbq_cooler.glb        (molded hard-sided party cooler, hinged lid, chrome latches, side handles, drain plug)
  - bbq_garden_gnome.glb  (classic lawn gnome: boots, cobalt tunic, belt, face, sculpted beard, pointed red hat)
  - bbq_dog_barnaby.glb   (golden retriever: torso, chest ruff, snout, floppy ears, collar + brass tag, tail, 4 legs)

All assets have origin at base center (Blender Z=0 -> Godot Y=0) and face -Y in Blender (+Z / -Z aligned).
"""
import math
import traceback
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "assets" / "models"
OUT_DIR.mkdir(parents=True, exist_ok=True)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for col in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras):
        for block in list(col):
            if block.users == 0:
                col.remove(block)


def make_pbr_mat(name, base_color, roughness=0.65, metallic=0.0, emission=None, emission_strength=0.0, coat=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if "Coat Weight" in bsdf.inputs and coat > 0.0:
            bsdf.inputs["Coat Weight"].default_value = coat
        if emission is not None and emission_strength > 0.0:
            if "Emission Color" in bsdf.inputs:
                bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
            if "Emission Strength" in bsdf.inputs:
                bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_bevel(obj, width=0.008, segments=2):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    bpy.ops.object.shade_smooth()


def set_mat(obj, mat):
    obj.data.materials.append(mat)


def export_glb(filename: str):
    out_path = str(OUT_DIR / filename)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"[exported] {out_path}", flush=True)


def build_bbq_grill():
    clear_scene()
    iron = make_pbr_mat("SmokerIron", (0.09, 0.09, 0.11), roughness=0.44, metallic=0.82)
    steel = make_pbr_mat("BrushedSteel", (0.68, 0.70, 0.73), roughness=0.28, metallic=0.92)
    wood = make_pbr_mat("ShelfOak", (0.36, 0.22, 0.12), roughness=0.78)
    rubber = make_pbr_mat("WheelRubber", (0.06, 0.06, 0.07), roughness=0.88)
    coal = make_pbr_mat("GlowingCoals", (0.95, 0.28, 0.05), roughness=0.9, emission=(1.0, 0.34, 0.06), emission_strength=4.0)
    dial_face = make_pbr_mat("TempDial", (0.94, 0.92, 0.86), roughness=0.25)

    # Barrel body (horizontal cylinder along X, Z=0.95 center)
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.38, depth=1.18, location=(0, 0, 0.95), rotation=(0, math.pi / 2, 0))
    barrel = bpy.context.active_object
    add_bevel(barrel, 0.01, 2)
    set_mat(barrel, iron)

    # End bands
    for bx in (-0.54, 0.0, 0.54):
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.392, depth=0.04, location=(bx, 0, 0.95), rotation=(0, math.pi / 2, 0))
        band = bpy.context.active_object
        set_mat(band, steel)

    # Open front firebox grate & glowing coals bed
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 1.18), scale=(0.98, 0.48, 0.08))
    coals = bpy.context.active_object
    add_bevel(coals, 0.015, 2)
    set_mat(coals, coal)

    for gi in range(-4, 5):
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.008, depth=0.98, location=(0, gi * 0.055, 1.24), rotation=(0, math.pi / 2, 0))
        set_mat(bpy.context.active_object, steel)

    # Chimney smokestack with rain cap
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.062, depth=0.58, location=(-0.56, 0.14, 1.38))
    stack = bpy.context.active_object
    set_mat(stack, iron)
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.09, depth=0.025, location=(-0.56, 0.14, 1.70))
    cap = bpy.context.active_object
    add_bevel(cap, 0.004, 1)
    set_mat(cap, steel)

    # Rear hinged lid + handle + thermometer dial
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.38, depth=1.08, location=(0, 0.24, 1.32), rotation=(math.pi * 0.18, math.pi / 2, 0))
    lid = bpy.context.active_object
    lid.scale = (1.0, 0.55, 0.55)
    add_bevel(lid, 0.008, 2)
    set_mat(lid, iron)

    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.018, depth=0.34, location=(0, -0.34, 1.25), rotation=(0, math.pi / 2, 0))
    set_mat(bpy.context.active_object, wood)
    bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.048, depth=0.025, location=(0, -0.37, 1.08), rotation=(math.pi / 2, 0, 0))
    set_mat(bpy.context.active_object, dial_face)

    # Wooden front prep shelf
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.49, 0.88), scale=(0.94, 0.24, 0.036))
    shelf = bpy.context.active_object
    add_bevel(shelf, 0.005, 2)
    set_mat(shelf, wood)

    # Right-side steel handle bar
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.016, depth=0.46, location=(0.72, 0, 0.98), rotation=(math.pi / 2, 0, 0))
    set_mat(bpy.context.active_object, wood)

    # 4 Splayed steel legs + lower rack + 2 rolling wheels on left side
    for lx in (-0.42, 0.42):
        for ly in (-0.25, 0.25):
            bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.026, depth=0.84, location=(lx, ly, 0.44))
            set_mat(bpy.context.active_object, iron)

    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.28), scale=(0.82, 0.46, 0.03))
    rack = bpy.context.active_object
    add_bevel(rack, 0.004, 1)
    set_mat(rack, iron)

    for wy in (-0.29, 0.29):
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.11, depth=0.05, location=(-0.44, wy, 0.11), rotation=(math.pi / 2, 0, 0))
        wh = bpy.context.active_object
        add_bevel(wh, 0.008, 2)
        set_mat(wh, rubber)
        bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.04, depth=0.06, location=(-0.44, wy, 0.11), rotation=(math.pi / 2, 0, 0))
        set_mat(bpy.context.active_object, steel)

    export_glb("bbq_grill.glb")


def build_bbq_picnic_table():
    clear_scene()
    cedar = make_pbr_mat("PicnicCedar", (0.42, 0.27, 0.15), roughness=0.84)
    dark_wood = make_pbr_mat("PicnicFrame", (0.28, 0.18, 0.10), roughness=0.88)
    cloth_red = make_pbr_mat("ClothRed", (0.82, 0.13, 0.12), roughness=0.76)
    cloth_white = make_pbr_mat("ClothCream", (0.95, 0.92, 0.87), roughness=0.80)

    # Tabletop planks (2.2m x 1.05m at Z=0.78)
    for pi in range(-2, 3):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, pi * 0.20, 0.78), scale=(2.20, 0.18, 0.045))
        p = bpy.context.active_object
        add_bevel(p, 0.006, 2)
        set_mat(p, cedar)

    # Checkered tablecloth runner draped slightly over ends
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.812), scale=(2.24, 0.96, 0.018))
    runner = bpy.context.active_object
    add_bevel(runner, 0.004, 1)
    set_mat(runner, cloth_red)

    for si in (-0.30, 0.0, 0.30):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, si, 0.818), scale=(2.26, 0.13, 0.012))
        s = bpy.context.active_object
        set_mat(s, cloth_white)

    # Draped end flaps
    for ex in (-1.12, 1.12):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(ex, 0, 0.72), scale=(0.018, 0.96, 0.18))
        set_mat(bpy.context.active_object, cloth_red)

    # Side benches (at Y = +/-0.72, Z=0.45)
    for side in (-1, 1):
        for bi in (-0.09, 0.09):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(0, side * 0.72 + bi, 0.45), scale=(2.18, 0.16, 0.04))
            b = bpy.context.active_object
            add_bevel(b, 0.005, 2)
            set_mat(b, cedar)

    # A-frame legs + cross braces
    for lx in (-0.78, 0.78):
        for side in (-1, 1):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(lx, side * 0.32, 0.39), scale=(0.08, 0.12, 0.84), rotation=(side * 0.34, 0, 0))
            leg = bpy.context.active_object
            add_bevel(leg, 0.005, 1)
            set_mat(leg, dark_wood)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(lx, 0, 0.42), scale=(0.07, 1.72, 0.09))
        brace = bpy.context.active_object
        add_bevel(brace, 0.004, 1)
        set_mat(brace, dark_wood)

    export_glb("bbq_picnic_table.glb")


def build_bbq_cooler():
    clear_scene()
    blue = make_pbr_mat("CoolerBlue", (0.12, 0.36, 0.78), roughness=0.28, coat=0.45)
    white = make_pbr_mat("CoolerLidWhite", (0.94, 0.95, 0.96), roughness=0.24, coat=0.5)
    chrome = make_pbr_mat("LatchChrome", (0.78, 0.80, 0.83), roughness=0.20, metallic=0.95)
    rubber = make_pbr_mat("HandleRubber", (0.10, 0.11, 0.12), roughness=0.82)

    # Lower tub (origin at Z=0)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.19), scale=(0.68, 0.44, 0.38))
    tub = bpy.context.active_object
    add_bevel(tub, 0.025, 3)
    set_mat(tub, blue)

    # Molded white hinged lid
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.415), scale=(0.71, 0.47, 0.08))
    lid = bpy.context.active_object
    add_bevel(lid, 0.02, 3)
    set_mat(lid, white)

    # Dual front latches
    for lx in (-0.21, 0.21):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(lx, -0.23, 0.36), scale=(0.055, 0.03, 0.095))
        latch = bpy.context.active_object
        add_bevel(latch, 0.005, 1)
        set_mat(latch, chrome)

    # Side molded grip handles
    for sx in (-0.36, 0.36):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(sx, 0, 0.28), scale=(0.035, 0.20, 0.045))
        h = bpy.context.active_object
        add_bevel(h, 0.008, 2)
        set_mat(h, rubber)

    # Drain plug
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.022, depth=0.03, location=(0.34, -0.14, 0.06), rotation=(0, math.pi / 2, 0))
    set_mat(bpy.context.active_object, white)

    export_glb("bbq_cooler.glb")


def build_bbq_garden_gnome():
    clear_scene()
    hat_red = make_pbr_mat("GnomeHatRed", (0.78, 0.11, 0.10), roughness=0.48, coat=0.25)
    tunic_blue = make_pbr_mat("GnomeTunicBlue", (0.14, 0.34, 0.72), roughness=0.55)
    skin = make_pbr_mat("GnomeSkin", (0.91, 0.72, 0.58), roughness=0.62)
    beard_white = make_pbr_mat("GnomeBeard", (0.94, 0.93, 0.90), roughness=0.82)
    boot_black = make_pbr_mat("GnomeBoots", (0.08, 0.07, 0.07), roughness=0.40)
    brass = make_pbr_mat("BeltBrass", (0.85, 0.66, 0.18), roughness=0.26, metallic=0.92)

    # Boots (base Z=0)
    for bx in (-0.09, 0.09):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.075, location=(bx, -0.04, 0.06))
        boot = bpy.context.active_object
        boot.scale = (0.88, 1.45, 0.80)
        bpy.ops.object.shade_smooth()
        set_mat(boot, boot_black)

    # Rounded tunic torso
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.20, radius2=0.14, depth=0.38, location=(0, 0, 0.28))
    tunic = bpy.context.active_object
    add_bevel(tunic, 0.015, 2)
    set_mat(tunic, tunic_blue)

    # Belt + brass buckle
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.175, depth=0.045, location=(0, 0, 0.26))
    set_mat(bpy.context.active_object, boot_black)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.178, 0.26), scale=(0.065, 0.025, 0.055))
    set_mat(bpy.context.active_object, brass)

    # Head + rosy nose
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, radius=0.135, location=(0, 0, 0.56))
    head = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    set_mat(head, skin)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.042, location=(0, -0.135, 0.555))
    nose = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    set_mat(nose, skin)

    # Full sculpted white beard
    bpy.ops.mesh.primitive_cone_add(vertices=18, radius1=0.135, radius2=0.025, depth=0.28, location=(0, -0.095, 0.42), rotation=(math.pi, 0, 0))
    beard = bpy.context.active_object
    beard.scale = (1.05, 0.72, 1.0)
    add_bevel(beard, 0.01, 2)
    set_mat(beard, beard_white)

    # Iconic pointed red hat (slightly tilted back)
    bpy.ops.mesh.primitive_cone_add(vertices=24, radius1=0.165, radius2=0.015, depth=0.38, location=(0, 0.03, 0.80), rotation=(-0.14, 0, 0))
    hat = bpy.context.active_object
    add_bevel(hat, 0.01, 2)
    set_mat(hat, hat_red)

    export_glb("bbq_garden_gnome.glb")


def build_bbq_dog_barnaby():
    clear_scene()
    fur = make_pbr_mat("GoldenFur", (0.82, 0.56, 0.24), roughness=0.88)
    fur_light = make_pbr_mat("GoldenRuff", (0.90, 0.70, 0.36), roughness=0.90)
    nose_mat = make_pbr_mat("DogNose", (0.06, 0.05, 0.05), roughness=0.25)
    collar_red = make_pbr_mat("CollarRed", (0.78, 0.14, 0.14), roughness=0.55)
    brass = make_pbr_mat("TagBrass", (0.90, 0.72, 0.20), roughness=0.24, metallic=0.94)

    # Torso (along Y axis, facing +Y)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=22, ring_count=14, radius=0.18, location=(0, 0, 0.36))
    body = bpy.context.active_object
    body.scale = (0.90, 1.92, 0.86)
    bpy.ops.object.shade_smooth()
    set_mat(body, fur)

    # Fluffy chest ruff
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=12, radius=0.15, location=(0, 0.22, 0.38))
    chest = bpy.context.active_object
    chest.scale = (0.95, 0.85, 1.05)
    bpy.ops.object.shade_smooth()
    set_mat(chest, fur_light)

    # Head + snout + nose
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=14, radius=0.135, location=(0, 0.36, 0.52))
    head = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    set_mat(head, fur)

    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.49, 0.48), scale=(0.11, 0.16, 0.095))
    snout = bpy.context.active_object
    add_bevel(snout, 0.025, 3)
    set_mat(snout, fur_light)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.032, location=(0, 0.57, 0.505))
    nose = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    set_mat(nose, nose_mat)

    # Floppy golden retriever ears
    for ex in (-0.125, 0.125):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.068, location=(ex, 0.34, 0.47), rotation=(0.18, 0, ex * 1.4))
        ear = bpy.context.active_object
        ear.scale = (0.45, 0.92, 1.45)
        bpy.ops.object.shade_smooth()
        set_mat(ear, fur)

    # Red collar + brass ID tag
    bpy.ops.mesh.primitive_torus_add(major_radius=0.13, minor_radius=0.02, location=(0, 0.27, 0.44), rotation=(0.45, 0, 0))
    set_mat(bpy.context.active_object, collar_red)
    bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.024, depth=0.008, location=(0, 0.37, 0.34), rotation=(math.pi / 2, 0, 0))
    set_mat(bpy.context.active_object, brass)

    # 4 legs (paws resting at Z=0)
    for lx in (-0.10, 0.10):
        for ly in (-0.21, 0.21):
            bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.044, depth=0.30, location=(lx, ly, 0.15))
            leg = bpy.context.active_object
            add_bevel(leg, 0.008, 1)
            set_mat(leg, fur)
            bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.048, location=(lx, ly + 0.02, 0.032))
            paw = bpy.context.active_object
            paw.scale = (0.95, 1.25, 0.65)
            bpy.ops.object.shade_smooth()
            set_mat(paw, fur_light)

    # Upward curved fluffy tail
    bpy.ops.mesh.primitive_cone_add(vertices=14, radius1=0.048, radius2=0.02, depth=0.34, location=(0, -0.39, 0.49), rotation=(-0.95, 0, 0))
    tail = bpy.context.active_object
    add_bevel(tail, 0.01, 2)
    set_mat(tail, fur_light)

    export_glb("bbq_dog_barnaby.glb")


if __name__ == "__main__":
    try:
        build_bbq_grill()
        build_bbq_picnic_table()
        build_bbq_cooler()
        build_bbq_garden_gnome()
        build_bbq_dog_barnaby()
        print("All 5 v0.10.0 BBQ Blender hero .glb assets exported cleanly!", flush=True)
    except Exception:
        traceback.print_exc()
        raise
