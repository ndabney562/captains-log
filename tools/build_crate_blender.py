"""Build Studio Blender 5.3.1 hero homestead_crate.glb (0.56m cube weathered slatted crate with iron corners)."""
import math
import os
import bpy
import bmesh
from mathutils import Matrix

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/homestead_crate.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, base_color, roughness=0.82, metallic=0.0, noise_scale=18.0, bump_strength=0.14):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.6

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = (base_color[0] * 0.72, base_color[1] * 0.72, base_color[2] * 0.72, 1.0)
    ramp.color_ramp.elements[1].position = 0.78
    ramp.color_ramp.elements[1].color = (min(1.0, base_color[0] * 1.15), min(1.0, base_color[1] * 1.15), min(1.0, base_color[2] * 1.15), 1.0)

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.015

    nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_beveled_box(name, size, loc, rot=(0.0, 0.0, 0.0), mat=None, bevel_w=0.006):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    bmesh.ops.bevel(
        bm,
        geom=bm.edges[:] + bm.verts[:],
        offset=bevel_w,
        segments=2,
        affect="EDGES",
        clamp_overlap=True,
    )
    bm.to_mesh(mesh)
    bm.free()

    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def build_crate():
    clear_scene()

    pine_mat = make_pbr_mat("CrateCedarPlanks", (0.42, 0.27, 0.14), roughness=0.84, metallic=0.0, noise_scale=16.0, bump_strength=0.16)
    trim_mat = make_pbr_mat("CrateDarkFrame", (0.31, 0.19, 0.09), roughness=0.86, metallic=0.0, noise_scale=20.0, bump_strength=0.18)
    iron_mat = make_pbr_mat("CrateIronBrackets", (0.12, 0.13, 0.15), roughness=0.42, metallic=0.84, noise_scale=28.0, bump_strength=0.08)

    # 0.56m x 0.56m x 0.56m outer footprint (matches RigidBody3D BoxShape3D exactly)
    S = 0.56
    H = S * 0.5  # 0.28
    inner = 0.49
    frame_t = 0.055
    frame_d = 0.036

    # Recessed slatted core box
    add_beveled_box("CrateCore", (inner, inner, inner), (0.0, 0.0, 0.0), mat=pine_mat, bevel_w=0.005)

    # 4 vertical corner posts
    p_off = H - frame_t * 0.5
    for sx in (-1, 1):
        for sy in (-1, 1):
            add_beveled_box(
                f"Post_{sx}_{sy}",
                (frame_t, frame_t, S),
                (sx * p_off, sy * p_off, 0.0),
                mat=trim_mat,
                bevel_w=0.005,
            )

    # Top & bottom horizontal perimeter rails along X and Y
    rail_len = S - frame_t * 1.4
    for sz in (-1, 1):
        z_pos = sz * (H - frame_t * 0.5)
        for sy in (-1, 1):
            add_beveled_box(
                f"RailX_{sz}_{sy}",
                (rail_len, frame_d, frame_t),
                (0.0, sy * (H - frame_d * 0.5), z_pos),
                mat=trim_mat,
                bevel_w=0.004,
            )
        for sx in (-1, 1):
            add_beveled_box(
                f"RailY_{sz}_{sx}",
                (frame_d, rail_len, frame_t),
                (sx * (H - frame_d * 0.5), 0.0, z_pos),
                mat=trim_mat,
                bevel_w=0.004,
            )

    # Diagonal cross-braces on all 4 vertical sides + recessed slat grooves
    diag_len = 0.54
    for sy in (-1, 1):
        add_beveled_box(
            f"DiagY_{sy}",
            (diag_len, 0.022, 0.052),
            (0.0, sy * (H - 0.024), 0.0),
            rot=(0.0, math.radians(45 * sy), 0.0),
            mat=pine_mat,
            bevel_w=0.003,
        )
    for sx in (-1, 1):
        add_beveled_box(
            f"DiagX_{sx}",
            (0.022, diag_len, 0.052),
            (sx * (H - 0.024), 0.0, 0.0),
            rot=(math.radians(45 * sx), 0.0, 0.0),
            mat=pine_mat,
            bevel_w=0.003,
        )

    # Top & bottom lid planks (3 slats each)
    for sz in (-1, 1):
        for i in (-1, 0, 1):
            add_beveled_box(
                f"LidSlat_{sz}_{i}",
                (inner, 0.145, 0.022),
                (0.0, i * 0.16, sz * (H - 0.015)),
                mat=pine_mat,
                bevel_w=0.003,
            )

    # 8 forged iron corner reinforcement caps
    cap_s = 0.072
    cap_off = H - cap_s * 0.5 + 0.004
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                add_beveled_box(
                    f"IronCap_{sx}_{sy}_{sz}",
                    (cap_s, cap_s, cap_s),
                    (sx * cap_off, sy * cap_off, sz * cap_off),
                    mat=iron_mat,
                    bevel_w=0.004,
                )

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED: {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


if __name__ == "__main__":
    build_crate()
