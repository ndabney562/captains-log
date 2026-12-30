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
import sys
import traceback
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pbr_png_helper as tex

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
        export_image_format="AUTO",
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


def _loft_gnome_part(name, stations, segs, mat, cap_ends=True, orient_to_path=False):
    """Loft a smooth sculpted organic mesh from (center_vec, rx, ry) stations with outward normals and cylindrical UVs."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    rings = []
    n_st = len(stations)
    prev_u = None
    for si, (c, rx, ry) in enumerate(stations):
        v_uv = si / max(1, n_st - 1)
        if orient_to_path and n_st >= 2:
            if si == 0:
                tang = stations[1][0] - stations[0][0]
            elif si == n_st - 1:
                tang = stations[-1][0] - stations[-2][0]
            else:
                tang = stations[si + 1][0] - stations[si - 1][0]
            if tang.length < 1e-6:
                tang = Vector((0.0, 0.0, 1.0))
            else:
                tang = tang.normalized()
            ref = Vector((0.0, 1.0, 0.0)) if abs(tang.dot(Vector((0.0, 1.0, 0.0)))) < 0.9 else Vector((0.0, 0.0, 1.0))
            u_axis = ref.cross(tang).normalized()
            if prev_u is not None and u_axis.dot(prev_u) < 0.0:
                u_axis = -u_axis
            v_axis = tang.cross(u_axis).normalized()
            prev_u = u_axis
        else:
            u_axis = Vector((1.0, 0.0, 0.0))
            v_axis = Vector((0.0, 1.0, 0.0))
        ring = []
        for s in range(segs):
            a = (s / segs) * math.tau
            ring.append(bm.verts.new(c + u_axis * (math.cos(a) * rx) + v_axis * (math.sin(a) * ry)))
        rings.append((ring, v_uv))
    for si in range(n_st - 1):
        r0, v0 = rings[si]
        r1, v1 = rings[si + 1]
        for s in range(segs):
            s2 = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
            u0, u1 = s / segs, (s + 1) / segs
            for loop, uv in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                loop[uv_layer].uv = uv
    if cap_ends:
        for idx, rev in ((0, True), (-1, False)):
            ring, v_uv = rings[idx]
            f = bm.faces.new(list(reversed(ring)) if rev else ring)
            for loop in f.loops:
                loop[uv_layer].uv = (0.5, v_uv)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def build_bbq_garden_gnome():
    """Hand-painted weathered ceramic PNW lawn gnome on a mossy flat stone plinth.
    Height ~0.92m, base flush at Z=0, facing -Y in Blender (+Z in Godot).
    """
    clear_scene()
    plinth_mat = tex.make_stone_mat("GnomeStonePlinth", (0.34, 0.35, 0.32), roughness=0.92, moss=0.32, seed=301)
    hat_red = tex.make_ceramic_mat("GnomeHatRed", (0.58, 0.11, 0.09), roughness=0.52, weather=0.28, seed=307)
    tunic_coat = tex.make_ceramic_mat("GnomeCoatSlateBlue", (0.14, 0.25, 0.42), roughness=0.60, weather=0.26, moss_bottom=0.30, seed=313)
    skin_mat = tex.make_ceramic_mat("GnomeSkinCeramic", (0.74, 0.56, 0.44), roughness=0.56, weather=0.18, seed=319)
    beard_mat = tex.make_ceramic_mat("GnomeBeardCarved", (0.76, 0.74, 0.69), roughness=0.80, weather=0.25, seed=325)
    leather_mat = tex.make_ceramic_mat("GnomeLeather", (0.16, 0.11, 0.08), roughness=0.58, weather=0.22, seed=331)
    brass_mat = tex.make_metal_mat("GnomeBrass", (0.72, 0.54, 0.18), size=128, roughness=0.34, metallic=0.88, rust=0.08, seed=337)
    eye_mat = tex.make_solid_pbr_mat("GnomeEyes", (0.04, 0.04, 0.05), roughness=0.12)
    lantern_glass = tex.make_solid_pbr_mat("GnomeLanternGlass", (0.86, 0.72, 0.42), roughness=0.22)

    # 1. Flat mossy stone garden plinth (keeps gnome planted upright on terrain)
    _loft_gnome_part(
        "StonePlinth",
        [
            (Vector((0.0, 0.0, 0.00)), 0.22, 0.20),
            (Vector((0.0, 0.0, 0.03)), 0.215, 0.195),
            (Vector((0.0, 0.0, 0.06)), 0.195, 0.175),
        ],
        segs=18,
        mat=plinth_mat,
    )

    # 2. Scuffed leather work boots with heels & upturned toes
    for sx in (-1, 1):
        _loft_gnome_part(
            f"Boot_{sx}",
            [
                (Vector((sx * 0.082, 0.02, 0.055)), 0.054, 0.075),
                (Vector((sx * 0.084, -0.02, 0.085)), 0.058, 0.095),
                (Vector((sx * 0.080, -0.005, 0.135)), 0.050, 0.060),
                (Vector((sx * 0.078, 0.005, 0.180)), 0.048, 0.050),
            ],
            segs=14,
            mat=leather_mat,
        )

    # 3. Sculpted plump belted coat (flared hem, pinched waist, rounded belly, broad shoulders)
    _loft_gnome_part(
        "CoatTorso",
        [
            (Vector((0.0, 0.00, 0.15)), 0.195, 0.170),
            (Vector((0.0, -0.01, 0.23)), 0.188, 0.175),
            (Vector((0.0, -0.02, 0.30)), 0.174, 0.165),  # belt waist
            (Vector((0.0, -0.015, 0.38)), 0.184, 0.168), # plump chest
            (Vector((0.0, 0.00, 0.46)), 0.155, 0.135),   # shoulders
            (Vector((0.0, 0.00, 0.51)), 0.105, 0.100),   # collar
        ],
        segs=20,
        mat=tunic_coat,
    )

    # Leather belt + sculpted brass buckle
    _loft_gnome_part(
        "Belt",
        [
            (Vector((0.0, -0.018, 0.275)), 0.180, 0.170),
            (Vector((0.0, -0.018, 0.322)), 0.180, 0.170),
        ],
        segs=20,
        mat=leather_mat,
    )
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0.0, -0.188, 0.298), scale=(0.072, 0.026, 0.062))
    buckle = bpy.context.active_object
    buckle.name = "BeltBuckle"
    add_bevel(buckle, 0.005, 2)
    set_mat(buckle, brass_mat)
    tex.add_box_uvs(buckle, scale=4.0)

    # 4. Sculpted arms & mittens: left hand on hip, right hand holding a miniature brass garden lantern
    _loft_gnome_part(
        "ArmLeft",
        [
            (Vector((-0.14, 0.00, 0.45)), 0.055, 0.055),
            (Vector((-0.22, -0.02, 0.37)), 0.050, 0.050),
            (Vector((-0.19, -0.08, 0.31)), 0.044, 0.044),
        ],
        segs=12,
        mat=tunic_coat,
        orient_to_path=True,
    )
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.042, location=(-0.165, -0.115, 0.305))
    hand_l = bpy.context.active_object
    hand_l.name = "HandLeft"
    bpy.ops.object.shade_smooth()
    set_mat(hand_l, skin_mat)
    tex.add_box_uvs(hand_l, scale=3.0)

    _loft_gnome_part(
        "ArmRight",
        [
            (Vector((0.14, 0.00, 0.45)), 0.055, 0.055),
            (Vector((0.21, -0.05, 0.39)), 0.050, 0.050),
            (Vector((0.19, -0.14, 0.37)), 0.044, 0.044),
        ],
        segs=12,
        mat=tunic_coat,
        orient_to_path=True,
    )
    bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.042, location=(0.185, -0.175, 0.370))
    hand_r = bpy.context.active_object
    hand_r.name = "HandRight"
    bpy.ops.object.shade_smooth()
    set_mat(hand_r, skin_mat)
    tex.add_box_uvs(hand_r, scale=3.0)

    # Miniature weathered brass lantern hanging from right hand
    lx, ly = 0.20, -0.20
    _loft_gnome_part("LanternBase", [(Vector((lx, ly, 0.21)), 0.052, 0.052), (Vector((lx, ly, 0.235)), 0.046, 0.046)], 12, brass_mat)
    _loft_gnome_part("LanternGlass", [(Vector((lx, ly, 0.235)), 0.036, 0.036), (Vector((lx, ly, 0.315)), 0.040, 0.040)], 12, lantern_glass)
    _loft_gnome_part("LanternCap", [(Vector((lx, ly, 0.315)), 0.055, 0.055), (Vector((lx, ly, 0.355)), 0.014, 0.014)], 12, brass_mat)

    # 5. Sculpted head, rounded cheeks, bulbous nose, recessed eyes & bushy brows
    _loft_gnome_part(
        "Head",
        [
            (Vector((0.0, 0.00, 0.49)), 0.105, 0.100),
            (Vector((0.0, -0.01, 0.56)), 0.128, 0.124),
            (Vector((0.0, 0.00, 0.63)), 0.118, 0.114),
            (Vector((0.0, 0.01, 0.67)), 0.085, 0.085),
        ],
        segs=18,
        mat=skin_mat,
    )
    # Rosy bulbous nose
    bpy.ops.mesh.primitive_uv_sphere_add(segments=14, ring_count=10, radius=0.044, location=(0.0, -0.132, 0.560))
    nose = bpy.context.active_object
    nose.name = "Nose"
    nose.scale = (1.08, 0.95, 0.92)
    bpy.ops.object.shade_smooth()
    set_mat(nose, skin_mat)
    tex.add_box_uvs(nose, scale=4.0)

    # Recessed dark eyes + expressive bushy eyebrows + ears
    for sx in (-1, 1):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.016, location=(sx * 0.046, -0.112, 0.594))
        eye = bpy.context.active_object
        eye.name = f"Eye_{sx}"
        bpy.ops.object.shade_smooth()
        set_mat(eye, eye_mat)

        _loft_gnome_part(
            f"Brow_{sx}",
            [
                (Vector((sx * 0.022, -0.124, 0.612)), 0.016, 0.016),
                (Vector((sx * 0.052, -0.120, 0.618)), 0.020, 0.018),
                (Vector((sx * 0.082, -0.105, 0.608)), 0.012, 0.012),
            ],
            segs=8,
            mat=beard_mat,
            orient_to_path=True,
        )
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=8, radius=0.028, location=(sx * 0.124, -0.01, 0.575))
        ear = bpy.context.active_object
        ear.name = f"Ear_{sx}"
        ear.scale = (0.55, 0.85, 1.15)
        bpy.ops.object.shade_smooth()
        set_mat(ear, skin_mat)
        tex.add_box_uvs(ear, scale=4.0)

    # 6. Layered carved full beard + curled mustache wings
    _loft_gnome_part(
        "BeardMain",
        [
            (Vector((0.0, -0.155, 0.30)), 0.032, 0.024),  # pointed beard tip
            (Vector((0.0, -0.152, 0.36)), 0.078, 0.050),
            (Vector((0.0, -0.140, 0.43)), 0.118, 0.072),
            (Vector((0.0, -0.115, 0.50)), 0.130, 0.082),
            (Vector((0.0, -0.085, 0.55)), 0.122, 0.070),
        ],
        segs=16,
        mat=beard_mat,
    )
    for sx in (-1, 1):
        _loft_gnome_part(
            f"Mustache_{sx}",
            [
                (Vector((sx * 0.015, -0.140, 0.534)), 0.024, 0.024),
                (Vector((sx * 0.058, -0.142, 0.526)), 0.030, 0.026),
                (Vector((sx * 0.105, -0.122, 0.514)), 0.022, 0.018),
                (Vector((sx * 0.128, -0.098, 0.522)), 0.010, 0.010),
            ],
            segs=10,
            mat=beard_mat,
            orient_to_path=True,
        )

    # 7. Organic slouching pointed red felt/ceramic cap (curved tip + rolled brim)
    _loft_gnome_part(
        "SlouchHat",
        [
            (Vector((0.00,  0.005, 0.615)), 0.146, 0.142), # rolled brim
            (Vector((0.00,  0.008, 0.650)), 0.142, 0.138),
            (Vector((0.005, 0.022, 0.710)), 0.124, 0.120),
            (Vector((0.018, 0.048, 0.780)), 0.092, 0.090),
            (Vector((0.040, 0.082, 0.850)), 0.058, 0.056),
            (Vector((0.072, 0.118, 0.905)), 0.028, 0.028),
            (Vector((0.095, 0.142, 0.922)), 0.010, 0.010), # curved bent tip
        ],
        segs=18,
        mat=hat_red,
    )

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
        if "--only-gnome" in sys.argv:
            build_bbq_garden_gnome()
        else:
            build_bbq_grill()
            build_bbq_picnic_table()
            build_bbq_cooler()
            build_bbq_garden_gnome()
            build_bbq_dog_barnaby()
            print("All 5 v0.10.0 BBQ Blender hero .glb assets exported cleanly!", flush=True)
    except Exception:
        traceback.print_exc()
        raise
