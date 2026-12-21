"""Blender 5.3.1 hero generator for Captain's Log weathered split-rail cedar fence segment (12.5m span)."""
import math
import os
import bpy
import bmesh

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/homestead_split_rail_fence.glb"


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


def add_beveled_box(name, size, loc, rot=(0.0, 0.0, 0.0), bevel_w=0.012, mat=None):
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.bevel(
        bm,
        geom=bm.edges[:],
        offset=bevel_w,
        segments=2,
        affect="EDGES",
        clamp_overlap=True,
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


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)

    cedar_post = make_mat("CedarPostWeathered", (0.28, 0.19, 0.12), roughness=0.92)
    cedar_rail = make_mat("CedarRailSplit", (0.34, 0.24, 0.15), roughness=0.90)
    cedar_cap = make_mat("CedarPostCap", (0.22, 0.15, 0.10), roughness=0.94)
    iron_strap = make_mat("IronTieBand", (0.14, 0.14, 0.15), roughness=0.48, metallic=0.82)

    # 12.5m span centered at X=0 (matches Vector2(-16.0, -3.5) and Vector2(3.5, 16.0))
    post_xs = [-6.25, -3.75, -1.25, 1.25, 3.75, 6.25]
    for i, px in enumerate(post_xs):
        lean_y = math.sin(i * 1.7) * 0.025
        lean_x = math.cos(i * 2.1) * 0.018
        h = 1.40 + (i % 2) * 0.04
        add_beveled_box(
            f"FencePost_{i}",
            (0.15, 0.15, h),
            (px, 0.0, h * 0.5 - 0.04),
            rot=(lean_x, lean_y, (i % 3 - 1) * 0.04),
            bevel_w=0.018,
            mat=cedar_post,
        )
        # Tapered weathered top cap
        add_beveled_box(
            f"FencePostCap_{i}",
            (0.17, 0.17, 0.045),
            (px, 0.0, h - 0.02),
            rot=(lean_x, lean_y, 0.0),
            bevel_w=0.012,
            mat=cedar_cap,
        )
        # Iron reinforcement collar near lower mortise
        add_beveled_box(
            f"IronBand_{i}",
            (0.165, 0.165, 0.035),
            (px, 0.0, 0.55),
            bevel_w=0.004,
            mat=iron_strap,
        )

    # Split horizontal rails between each pair of posts (two heights: 0.55m and 1.05m)
    for seg_i in range(len(post_xs) - 1):
        x0 = post_xs[seg_i]
        x1 = post_xs[seg_i + 1]
        cx = (x0 + x1) * 0.5
        span = (x1 - x0) + 0.16
        for row_i, rz in enumerate((0.55, 1.05)):
            camber = ((seg_i + row_i) % 2 - 0.5) * 0.022
            z_off = ((seg_i * 3 + row_i) % 3 - 1) * 0.015
            add_beveled_box(
                f"SplitRail_{seg_i}_{row_i}",
                (span, 0.085, 0.105),
                (cx, 0.055 if row_i == 0 else -0.055, rz + z_off),
                rot=(0.0, camber, 0.0),
                bevel_w=0.016,
                mat=cedar_rail,
            )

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
