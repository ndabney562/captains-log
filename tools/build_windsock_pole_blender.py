"""Blender 5.3.1 hero generator for Captain's Log weathered cedar windsock mast & forged iron swivel collar."""
import math
import os
import bpy
import bmesh

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/homestead_windsock_pole.glb"


def make_mat(name, color, roughness=0.88, metallic=0.0):
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF") if mat.use_nodes else None
    if bsdf is None:
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


def add_cylinder(name, r_bot, r_top, height, loc, segs=16, mat=None, rot=(0.0, 0.0, 0.0)):
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=r_bot,
        radius2=r_top,
        depth=height,
    )
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def add_beveled_box(name, size, loc, rot=(0.0, 0.0, 0.0), bevel_w=0.008, mat=None):
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel_w, segments=2, affect="EDGES", clamp_overlap=True)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)

    cedar_mast = make_mat("CedarWindsockMast", (0.31, 0.21, 0.13), roughness=0.90)
    stone_base = make_mat("FieldstoneBaseCollar", (0.36, 0.35, 0.32), roughness=0.94)
    iron_dark = make_mat("ForgedIronHardware", (0.13, 0.14, 0.16), roughness=0.42, metallic=0.86)
    brass_cap = make_mat("WeatheredBrassCap", (0.58, 0.44, 0.18), roughness=0.38, metallic=0.82)

    # Tapered 4.2m weathered cedar mast (Z-up in Blender -> Y-up in glTF)
    add_cylinder("CedarMast", 0.072, 0.044, 4.18, (0.0, 0.0, 2.09), segs=18, mat=cedar_mast)

    # Octagonal stone footing collar & iron anchor strap at base
    add_cylinder("StoneFooting", 0.24, 0.19, 0.28, (0.0, 0.0, 0.14), segs=8, mat=stone_base)
    add_cylinder("BaseIronCollar", 0.082, 0.080, 0.09, (0.0, 0.0, 0.32), segs=16, mat=iron_dark)

    # Mid-mast iron reinforcement band + 4 guy-wire lug brackets
    add_cylinder("MidIronBand", 0.064, 0.064, 0.07, (0.0, 0.0, 2.25), segs=16, mat=iron_dark)
    for i in range(4):
        ang = i * (math.pi * 0.5)
        add_beveled_box(
            f"GuyLug_{i}",
            (0.06, 0.025, 0.045),
            (math.cos(ang) * 0.075, math.sin(ang) * 0.075, 2.25),
            rot=(0.0, 0.0, ang),
            bevel_w=0.004,
            mat=iron_dark,
        )

    # Top forged iron swivel collar (at z=4.05 matching _windsock_pivot) + cardinal cross-arms + brass finial
    add_cylinder("TopSwivelCollar", 0.056, 0.056, 0.12, (0.0, 0.0, 4.04), segs=16, mat=iron_dark)
    add_beveled_box("CrossArmX", (0.52, 0.022, 0.022), (0.0, 0.0, 3.82), bevel_w=0.004, mat=iron_dark)
    add_beveled_box("CrossArmY", (0.022, 0.52, 0.022), (0.0, 0.0, 3.82), bevel_w=0.004, mat=iron_dark)
    add_cylinder("FinialNeck", 0.046, 0.022, 0.08, (0.0, 0.0, 4.21), segs=14, mat=brass_cap)
    add_cylinder("FinialBall", 0.036, 0.036, 0.07, (0.0, 0.0, 4.27), segs=14, mat=brass_cap)

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
    )
    print(f"Exported {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


if __name__ == "__main__":
    build()
