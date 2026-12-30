"""Build Studio Blender 5.3.1 hero homestead_cabin_roof.glb (13.6x2.9x8.6m standing-seam corrugated tin gable roof)."""
import math
import os
import sys
from pathlib import Path
import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pbr_png_helper as tex

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/homestead_cabin_roof.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def add_beam(name, loc, scale, rot=(0.0, 0.0, 0.0), mat=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.015
    bev.segments = 2
    bpy.ops.object.modifier_apply(modifier=bev.name)
    if mat:
        obj.data.materials.append(mat)
    return obj


def main():
    clear_scene()
    # Dimensions match Godot PrismMesh(13.6, 2.9, 8.6):
    # Blender X = Godot X (13.6m span along ridge), Blender Y = Godot Z (8.6m depth), Blender Z = Godot Y (2.9m height)
    span_x = 13.6
    depth_y = 8.6
    height_z = 2.9
    half_x = span_x * 0.5
    half_y = depth_y * 0.5
    half_z = height_z * 0.5

    tin_mat = tex.make_metal_mat("GalvanizedTin", (0.34, 0.37, 0.39), roughness=0.46, metallic=0.78, rust=0.14, seed=461)
    ridge_mat = tex.make_metal_mat("RidgeCapSteel", (0.24, 0.27, 0.29), roughness=0.42, metallic=0.82, rust=0.10, seed=467)
    wood_mat = tex.make_wood_mat("CedarGableTrim", (0.26, 0.19, 0.13), roughness=0.88, seed=479)

    # 1. Solid triangular gable core (timber framing + gable walls)
    mesh = bpy.data.meshes.new("GableCoreMesh")
    core = bpy.data.objects.new("GableCore", mesh)
    bpy.context.collection.objects.link(core)
    bm = bmesh.new()
    v_fl = bm.verts.new(Vector((-half_x + 0.15, -half_y + 0.18, -half_z)))
    v_fr = bm.verts.new(Vector((half_x - 0.15, -half_y + 0.18, -half_z)))
    v_bl = bm.verts.new(Vector((-half_x + 0.15, half_y - 0.18, -half_z)))
    v_br = bm.verts.new(Vector((half_x - 0.15, half_y - 0.18, -half_z)))
    v_tl = bm.verts.new(Vector((-half_x + 0.15, 0.0, half_z - 0.06)))
    v_tr = bm.verts.new(Vector((half_x - 0.15, 0.0, half_z - 0.06)))
    bm.faces.new((v_fl, v_fr, v_br, v_bl))
    bm.faces.new((v_fl, v_bl, v_tl))
    bm.faces.new((v_fr, v_tr, v_br))
    bm.faces.new((v_fl, v_tl, v_tr, v_fr))
    bm.faces.new((v_bl, v_br, v_tr, v_tl))
    bm.to_mesh(mesh)
    bm.free()
    core.data.materials.append(wood_mat)

    # 2. Sloped roof deck panels + 22 standing-seam metal ribs on both slopes
    slope_len = math.hypot(half_y, height_z) + 0.25
    pitch_rad = math.atan2(height_z, half_y)

    for sign in (-1.0, 1.0):
        mid_y = sign * (half_y * 0.5)
        mid_z = 0.04
        rot_x = -sign * pitch_rad
        add_beam(f"TinDeck_{'N' if sign < 0 else 'S'}", (0.0, mid_y, mid_z), (span_x + 0.16, slope_len, 0.07), rot=(rot_x, 0.0, 0.0), mat=tin_mat)
        # Standing seams spaced every ~0.62m along X
        num_ribs = 22
        for i in range(num_ribs + 1):
            rx = -half_x + (span_x * i / num_ribs)
            add_beam(
                f"Seam_{'N' if sign < 0 else 'S'}_{i}",
                (rx, mid_y, mid_z + 0.055),
                (0.045, slope_len + 0.02, 0.06),
                rot=(rot_x, 0.0, 0.0),
                mat=ridge_mat,
            )

    # 3. Full-length metal ridge cap along apex
    add_beam("RidgeCap", (0.0, 0.0, half_z + 0.06), (span_x + 0.24, 0.34, 0.14), mat=ridge_mat)

    # 4. Eave fascia boards along front & back edges
    for sign in (-1.0, 1.0):
        add_beam(f"Fascia_{'N' if sign < 0 else 'S'}", (0.0, sign * (half_y + 0.04), -half_z - 0.04), (span_x + 0.20, 0.12, 0.24), mat=wood_mat)

    for obj in bpy.data.objects:
        if obj.type == "MESH":
            for poly in obj.data.polygons:
                poly.use_smooth = False

    tex.apply_box_uvs_all(scale=0.35)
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
