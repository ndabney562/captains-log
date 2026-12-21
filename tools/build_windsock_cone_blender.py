"""Blender 5.3.1 hero generator for Captain's Log ribbed canvas windsock segment GLB."""
import math
import os
import bpy
import bmesh

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/homestead_windsock_cone.glb"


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


def add_open_sleeve(name, r_front, r_back, length, segs=24, rings=6, mat=None):
    """Create a subtly pleated open-ended canvas sleeve along -Y (which maps to +Z in glTF Y-up)."""
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    ring_verts = []
    for ri in range(rings + 1):
        t = ri / float(rings)
        y = -t * length
        base_r = r_front * (1.0 - t) + r_back * t
        # Subtle fabric billow mid-segment
        billow = 0.008 * math.sin(t * math.pi)
        verts = []
        for si in range(segs):
            ang = (si / float(segs)) * 2.0 * math.pi
            pleat = 0.005 * math.sin(ang * 8.0) * math.sin(t * math.pi)
            r = base_r + billow + pleat
            v = bm.verts.new((math.cos(ang) * r, y, math.sin(ang) * r))
            verts.append(v)
        ring_verts.append(verts)

    for ri in range(rings):
        for si in range(segs):
            si_next = (si + 1) % segs
            bm.faces.new((
                ring_verts[ri][si],
                ring_verts[ri][si_next],
                ring_verts[ri + 1][si_next],
                ring_verts[ri + 1][si],
            ))

    # Solidify slightly so both exterior and interior of the windsock are visible
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    if mat:
        obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    mod = obj.modifiers.new(name="CanvasThickness", type="SOLIDIFY")
    mod.thickness = 0.008
    mod.offset = 0.0
    return obj


def add_hoop_ring(name, major_r, minor_r, y_pos, segs=24, mat=None):
    """Create a stitched hem cuff or forged iron mouth hoop around the -Y axis."""
    mesh = bpy.data.meshes.new(name + "_mesh")
    bm = bmesh.new()
    tube_segs = 10
    rings = []
    for i in range(segs):
        theta = (i / float(segs)) * 2.0 * math.pi
        cx = math.cos(theta) * major_r
        cz = math.sin(theta) * major_r
        ring = []
        for j in range(tube_segs):
            phi = (j / float(tube_segs)) * 2.0 * math.pi
            rad = major_r + math.cos(phi) * minor_r
            y = y_pos + math.sin(phi) * minor_r
            ring.append(bm.verts.new((math.cos(theta) * rad, y, math.sin(theta) * rad)))
        rings.append(ring)

    for i in range(segs):
        inext = (i + 1) % segs
        for j in range(tube_segs):
            jnext = (j + 1) % tube_segs
            bm.faces.new((rings[i][j], rings[inext][j], rings[inext][jnext], rings[i][jnext]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    if mat:
        obj.data.materials.append(mat)
    bpy.context.collection.objects.link(obj)
    return obj


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)

    orange_canvas = make_mat("AviationOrangeCanvas", (0.88, 0.31, 0.10), roughness=0.90)
    cream_canvas = make_mat("WeatheredCreamCanvas", (0.91, 0.87, 0.79), roughness=0.92)
    iron_hoop = make_mat("ForgedMouthHoop", (0.15, 0.16, 0.18), roughness=0.45, metallic=0.82)

    # Two-tone ribbed canvas segment (length 0.36m along -Y -> +Z in Godot)
    add_open_sleeve("CanvasBandFront", 0.24, 0.225, 0.18, segs=24, rings=4, mat=orange_canvas)
    rear = add_open_sleeve("CanvasBandRear", 0.225, 0.21, 0.18, segs=24, rings=4, mat=cream_canvas)
    rear.location = (0.0, -0.18, 0.0)

    # Reinforced mouth hoop & stitched rear cuff
    add_hoop_ring("MouthHoop", 0.242, 0.010, -0.004, segs=24, mat=iron_hoop)
    add_hoop_ring("MidSeamCuff", 0.227, 0.007, -0.18, segs=24, mat=cream_canvas)
    add_hoop_ring("RearHemCuff", 0.212, 0.007, -0.356, segs=24, mat=orange_canvas)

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
