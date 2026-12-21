#!/usr/bin/env python3
"""
Outhouse Airlift (Captain's Log) — v0.10.1 Headless Blender 5.3.1 Big Dave Hero Character Generator
Exports bbq_big_dave.glb (origin at feet center Z=0 -> Godot Y=0, facing +Y -> Godot -Z/+Z):
  - White sneakers + socks + khaki cargo shorts + calves
  - Bright red Hawaiian BBQ shirt with rolled short sleeves + collar
  - Crisp white BBQ apron with neck strap + waist ties + front pocket
  - Muscular tanned forearms + hands holding steel grilling tongs
  - Expressive head: sculpted jaw, sunglasses, mustache, dad baseball cap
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


def make_pbr_mat(name, base_color, roughness=0.65, metallic=0.0, coat=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
        bsdf.inputs["Roughness"].default_value = roughness
        bsdf.inputs["Metallic"].default_value = metallic
        if "Coat Weight" in bsdf.inputs and coat > 0.0:
            bsdf.inputs["Coat Weight"].default_value = coat
    return mat


def add_bevel(obj, width=0.008, segments=2):
    mod = obj.modifiers.new(name="Bevel", type="BEVEL")
    mod.width = width
    mod.segments = segments
    mod.limit_method = "ANGLE"
    bpy.ops.object.shade_smooth()


def set_mat(obj, mat):
    obj.data.materials.append(mat)


def build_big_dave():
    clear_scene()
    shirt_red = make_pbr_mat("HawaiianRed", (0.82, 0.14, 0.13), roughness=0.72)
    shirt_accent = make_pbr_mat("HawaiianGold", (0.94, 0.72, 0.18), roughness=0.74)
    apron_white = make_pbr_mat("ApronCotton", (0.95, 0.94, 0.90), roughness=0.84)
    shorts_khaki = make_pbr_mat("CargoKhaki", (0.64, 0.56, 0.40), roughness=0.86)
    skin = make_pbr_mat("DadSkin", (0.90, 0.70, 0.55), roughness=0.58)
    shoe_white = make_pbr_mat("NewBalanceWhite", (0.93, 0.93, 0.95), roughness=0.45)
    shoe_sole = make_pbr_mat("SoleRubber", (0.28, 0.30, 0.32), roughness=0.78)
    hair_brown = make_pbr_mat("DadMustache", (0.24, 0.16, 0.10), roughness=0.82)
    cap_navy = make_pbr_mat("CapNavy", (0.10, 0.18, 0.36), roughness=0.68)
    shades_black = make_pbr_mat("ShadesLens", (0.04, 0.05, 0.07), roughness=0.10, metallic=0.35, coat=0.8)
    steel = make_pbr_mat("TongSteel", (0.76, 0.78, 0.82), roughness=0.22, metallic=0.95)
    belt_leather = make_pbr_mat("BeltLeather", (0.16, 0.10, 0.06), roughness=0.46)

    # White dad sneakers (resting at Z=0)
    for sx in (-0.13, 0.13):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(sx, 0.04, 0.045), scale=(0.13, 0.25, 0.08))
        shoe = bpy.context.active_object
        add_bevel(shoe, 0.025, 2)
        set_mat(shoe, shoe_white)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(sx, 0.04, 0.015), scale=(0.135, 0.26, 0.025))
        sole = bpy.context.active_object
        add_bevel(sole, 0.008, 1)
        set_mat(sole, shoe_sole)
        # White tube socks
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.052, depth=0.12, location=(sx, 0.0, 0.13))
        set_mat(bpy.context.active_object, shoe_white)
        # Calves
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.062, depth=0.28, location=(sx, 0.0, 0.31))
        set_mat(bpy.context.active_object, skin)
        # Cargo shorts legs
        bpy.ops.mesh.primitive_cylinder_add(vertices=18, radius=0.115, depth=0.34, location=(sx, 0.0, 0.56))
        short_leg = bpy.context.active_object
        add_bevel(short_leg, 0.015, 2)
        set_mat(short_leg, shorts_khaki)

    # Pelvis / waist + leather belt
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.72), scale=(0.44, 0.28, 0.20))
    hips = bpy.context.active_object
    add_bevel(hips, 0.04, 3)
    set_mat(hips, shorts_khaki)

    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.245, depth=0.05, location=(0, 0, 0.80))
    belt = bpy.context.active_object
    belt.scale = (1.0, 0.72, 1.0)
    set_mat(belt, belt_leather)

    # Barrel-chested torso in red Hawaiian BBQ shirt
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=0.28, location=(0, 0.01, 1.08))
    torso = bpy.context.active_object
    torso.scale = (0.98, 0.76, 1.18)
    bpy.ops.object.shade_smooth()
    set_mat(torso, shirt_red)

    # Gold Hawaiian floral pocket/collar accent bands
    bpy.ops.mesh.primitive_torus_add(major_radius=0.125, minor_radius=0.025, location=(0, 0.0, 1.38))
    collar = bpy.context.active_object
    set_mat(collar, shirt_accent)

    for ax, ay, az in ((-0.16, 0.17, 1.24), (0.16, 0.19, 1.08), (-0.18, -0.15, 1.14), (0.18, -0.14, 1.22)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.045, location=(ax, ay, az))
        fl = bpy.context.active_object
        fl.scale = (1.0, 0.45, 1.0)
        set_mat(fl, shirt_accent)

    # Crisp white BBQ apron (front bib + skirt + front pocket + neck strap)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.215, 0.96), scale=(0.38, 0.035, 0.64))
    apron = bpy.context.active_object
    add_bevel(apron, 0.012, 2)
    set_mat(apron, apron_white)

    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.238, 0.94), scale=(0.24, 0.018, 0.16))
    pocket = bpy.context.active_object
    add_bevel(pocket, 0.006, 1)
    set_mat(pocket, apron_white)

    # Apron waist ties wrapping around sides
    bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.25, depth=0.035, location=(0, 0, 0.90))
    tie = bpy.context.active_object
    tie.scale = (1.04, 0.78, 1.0)
    set_mat(tie, apron_white)

    # Shoulders, short sleeves, arms & hands
    for side in (-1, 1):
        bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.095, depth=0.22, location=(side * 0.31, 0, 1.26), rotation=(0, side * 0.45, 0))
        sleeve = bpy.context.active_object
        add_bevel(sleeve, 0.015, 2)
        set_mat(sleeve, shirt_red)

        rot_x = 0.55 if side == 1 else 0.18
        bpy.ops.mesh.primitive_cylinder_add(vertices=14, radius=0.062, depth=0.34, location=(side * 0.38, 0.07 if side == 1 else 0.02, 1.07), rotation=(rot_x, side * 0.18, 0))
        arm = bpy.context.active_object
        add_bevel(arm, 0.01, 1)
        set_mat(arm, skin)

        hy = 0.20 if side == 1 else 0.06
        hz = 0.96 if side == 1 else 0.92
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=10, radius=0.058, location=(side * 0.41, hy, hz))
        hand = bpy.context.active_object
        bpy.ops.object.shade_smooth()
        set_mat(hand, skin)

    # Steel grilling tongs held in right hand
    for tx in (-0.015, 0.015):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0.41 + tx, 0.33, 0.99), scale=(0.012, 0.32, 0.018), rotation=(0.22, 0, tx * -1.4))
        blade = bpy.context.active_object
        add_bevel(blade, 0.002, 1)
        set_mat(blade, steel)

    # Neck & head
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.085, depth=0.14, location=(0, 0, 1.42))
    set_mat(bpy.context.active_object, skin)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=22, ring_count=16, radius=0.165, location=(0, 0.01, 1.60))
    head = bpy.context.active_object
    head.scale = (0.94, 0.98, 1.08)
    bpy.ops.object.shade_smooth()
    set_mat(head, skin)

    # Ears & nose
    for ex in (-0.155, 0.155):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.036, location=(ex, 0.0, 1.59))
        set_mat(bpy.context.active_object, skin)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.036, location=(0, 0.168, 1.58))
    nose = bpy.context.active_object
    nose.scale = (0.9, 1.15, 0.85)
    set_mat(nose, skin)

    # Classic dad mustache
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.158, 1.535), scale=(0.12, 0.035, 0.038))
    stache = bpy.context.active_object
    add_bevel(stache, 0.012, 2)
    set_mat(stache, hair_brown)

    # Cool sunglasses
    for gx in (-0.058, 0.058):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(gx, 0.152, 1.625), scale=(0.075, 0.025, 0.048))
        lens = bpy.context.active_object
        add_bevel(lens, 0.006, 1)
        set_mat(lens, shades_black)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.158, 1.635), scale=(0.06, 0.015, 0.012))
    set_mat(bpy.context.active_object, shades_black)

    # Navy baseball cap with curved front brim
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=0.172, location=(0, 0.0, 1.69))
    crown = bpy.context.active_object
    crown.scale = (0.96, 1.0, 0.62)
    bpy.ops.object.shade_smooth()
    set_mat(crown, cap_navy)

    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.18, 1.685), scale=(0.20, 0.17, 0.018), rotation=(0.10, 0, 0))
    brim = bpy.context.active_object
    add_bevel(brim, 0.008, 2)
    set_mat(brim, cap_navy)

    out_path = str(OUT_DIR / "bbq_big_dave.glb")
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        export_apply=True,
        export_materials="EXPORT",
    )
    print(f"[exported] {out_path}", flush=True)


if __name__ == "__main__":
    try:
        build_big_dave()
        print("Big Dave hero .glb exported cleanly!", flush=True)
    except Exception:
        traceback.print_exc()
        raise
