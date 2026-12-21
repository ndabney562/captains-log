"""Build Studio Blender 5.3.1 hero valley_hawk_body.glb, valley_hawk_wing_l.glb, and valley_hawk_wing_r.glb."""
import math
import os
import bpy
import bmesh

OUT_DIR = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, base_color, roughness=0.84, metallic=0.0, noise_scale=22.0, bump_strength=0.10):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic

    tc = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 5.0

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (base_color[0] * 0.72, base_color[1] * 0.72, base_color[2] * 0.72, 1.0)
    ramp.color_ramp.elements[1].position = 0.80
    ramp.color_ramp.elements[1].color = (min(1.0, base_color[0] * 1.15), min(1.0, base_color[1] * 1.15), min(1.0, base_color[2] * 1.15), 1.0)

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.01

    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_ellipsoid(name, radii, loc, rot=(0.0, 0.0, 0.0), mat=None, segs=16, rings=10):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=1.0)
    bmesh.ops.scale(bm, vec=radii, verts=bm.verts)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def add_feather_blade(name, length, width, thickness, loc, rot=(0.0, 0.0, 0.0), mat=None):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(length, width, thickness), verts=bm.verts)
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(width, thickness) * 0.28, segments=2, affect="EDGES", clamp_overlap=True)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    os.makedirs(OUT_DIR, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED: {path} ({os.path.getsize(path)} bytes)")


def build_body():
    clear_scene()
    dark_plumage = make_pbr_mat("HawkDarkBrown", (0.19, 0.13, 0.09), roughness=0.86)
    breast_cream = make_pbr_mat("HawkCreamBreast", (0.76, 0.68, 0.56), roughness=0.88)
    tail_russet = make_pbr_mat("HawkRussetTail", (0.58, 0.21, 0.11), roughness=0.84)
    beak_gold = make_pbr_mat("HawkGoldBeak", (0.86, 0.66, 0.16), roughness=0.35, metallic=0.1)
    eye_dark = make_pbr_mat("HawkEye", (0.04, 0.04, 0.05), roughness=0.15)

    # Note: Blender +Y maps to Godot -Z (forward in look_at), Blender -Y maps to Godot +Z (tail)
    # Sculpted streamlined raptor torso
    add_ellipsoid("Torso", (0.135, 0.34, 0.115), (0.0, 0.0, 0.0), mat=dark_plumage)
    add_ellipsoid("Breast", (0.115, 0.24, 0.085), (0.0, 0.05, -0.045), mat=breast_cream)

    # Neck & head facing forward (+Y in Blender -> -Z in Godot)
    add_ellipsoid("Head", (0.075, 0.105, 0.075), (0.0, 0.36, 0.03), mat=dark_plumage)
    # Hooked raptor beak
    add_ellipsoid("BeakUpper", (0.028, 0.075, 0.026), (0.0, 0.47, 0.02), rot=(math.radians(-18), 0.0, 0.0), mat=beak_gold)
    add_ellipsoid("BeakTip", (0.018, 0.038, 0.022), (0.0, 0.515, -0.005), rot=(math.radians(-58), 0.0, 0.0), mat=beak_gold)
    # Eyes
    for sx in (-1, 1):
        add_ellipsoid(f"Eye_{sx}", (0.016, 0.018, 0.018), (sx * 0.058, 0.40, 0.05), mat=eye_dark, segs=10, rings=6)

    # Fanned Red-Tailed Hawk tail feathers (-Y in Blender -> +Z in Godot)
    for i in range(-3, 4):
        yaw = math.radians(i * 9.5)
        tx = math.sin(yaw) * 0.16
        ty = -0.34 - math.cos(yaw) * 0.14
        add_feather_blade(
            f"TailFeather_{i}",
            0.075,
            0.34,
            0.016,
            (tx, ty, 0.005 * abs(i)),
            rot=(0.0, 0.0, yaw),
            mat=tail_russet,
        )

    export_glb("valley_hawk_body.glb")


def build_wing(side: int):
    # side = -1 for left wing (-X), +1 for right wing (+X)
    clear_scene()
    dark_plumage = make_pbr_mat("HawkWingDark", (0.18, 0.12, 0.08), roughness=0.86)
    mid_plumage = make_pbr_mat("HawkWingMid", (0.31, 0.22, 0.15), roughness=0.88)
    tip_plumage = make_pbr_mat("HawkWingTips", (0.11, 0.08, 0.06), roughness=0.84)

    # Inner airfoil arm (origin is shoulder pivot)
    add_feather_blade(
        "WingInner",
        0.46,
        0.30,
        0.042,
        (side * 0.23, -0.02, 0.0),
        rot=(math.radians(4), 0.0, math.radians(-6 * side)),
        mat=dark_plumage,
    )
    # Outer tapered wing section
    add_feather_blade(
        "WingOuter",
        0.44,
        0.23,
        0.028,
        (side * 0.62, -0.06, 0.012),
        rot=(math.radians(3), math.radians(-4 * side), math.radians(-14 * side)),
        mat=mid_plumage,
    )
    # 5 fanned primary flight feathers at wingtip
    for i in range(5):
        frac = i / 4.0
        px = side * (0.76 + frac * 0.20)
        py = -0.02 - frac * 0.17
        pz = 0.018 + (1.0 - frac) * 0.015
        yaw = math.radians((-8 - frac * 28) * side)
        add_feather_blade(
            f"Primary_{i}",
            0.24 - frac * 0.04,
            0.058,
            0.014,
            (px, py, pz),
            rot=(0.0, math.radians(-6 * side), yaw),
            mat=tip_plumage,
        )

    export_glb("valley_hawk_wing_l.glb" if side < 0 else "valley_hawk_wing_r.glb")


if __name__ == "__main__":
    build_body()
    build_wing(-1)
    build_wing(1)
