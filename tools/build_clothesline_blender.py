"""Build Studio Blender 5.3.1 hero homestead_clothesline.glb (weathered timber T-posts, catenary rope, clothespins, draped laundry)."""
import math
import os
import bpy
import bmesh
from mathutils import Vector

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/homestead_clothesline.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, base_color, roughness=0.86, metallic=0.0, noise_scale=16.0, bump_strength=0.14):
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


def add_beveled_beam(name, location, scale, rotation=(0.0, 0.0, 0.0), mat=None):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=location, rotation=rotation)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.014
    bev.segments = 2
    bpy.ops.object.modifier_apply(modifier=bev.name)
    if mat:
        obj.data.materials.append(mat)
    return obj


def build_t_post(side_name, x_pos, wood_mat, iron_mat):
    # Main vertical weathered cedar post (ground y=0 -> z=0 in Blender)
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.095, depth=3.75, location=(x_pos, 0.0, 1.875))
    post = bpy.context.active_object
    post.name = f"Post_{side_name}"
    post.data.materials.append(wood_mat)

    # Top crossbar (T-arm along Y in Blender -> Z in Godot)
    add_beveled_beam(f"Crossbar_{side_name}", (x_pos, 0.0, 3.55), (0.14, 1.15, 0.12), mat=wood_mat)

    # Angled diagonal support braces
    for sign in (-1.0, 1.0):
        add_beveled_beam(
            f"Brace_{side_name}_{'L' if sign < 0 else 'R'}",
            (x_pos, sign * 0.28, 3.24),
            (0.08, 0.62, 0.08),
            rotation=(sign * math.radians(42.0), 0.0, 0.0),
            mat=wood_mat,
        )

    # Iron eye-bolts on crossbar for clothesline rope
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.045,
        minor_radius=0.012,
        major_segments=12,
        minor_segments=6,
        location=(x_pos + (-0.08 if x_pos > 0 else 0.08), 0.0, 3.55),
        rotation=(0.0, math.radians(90.0), 0.0),
    )
    bolt = bpy.context.active_object
    bolt.name = f"EyeBolt_{side_name}"
    bolt.data.materials.append(iron_mat)


def rope_z_at(x_pos):
    # Gentle catenary sag between x=-8.0 and x=8.0
    t = x_pos / 8.0
    return 3.55 - 0.32 * (1.0 - t * t)


def build_catenary_rope(rope_mat):
    curve_data = bpy.data.curves.new("ClotheslineRopeCurve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = 0.015
    curve_data.bevel_resolution = 4

    spline = curve_data.splines.new("POLY")
    steps = 32
    spline.points.add(steps)
    for i in range(steps + 1):
        u = i / steps
        x = -8.0 + 16.0 * u
        z = rope_z_at(x)
        spline.points[i].co = (x, 0.0, z, 1.0)

    curve_obj = bpy.data.objects.new("ClotheslineRope", curve_data)
    bpy.context.collection.objects.link(curve_obj)
    bpy.context.view_layer.objects.active = curve_obj
    curve_obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    mesh_obj = bpy.context.active_object
    mesh_obj.data.materials.append(rope_mat)
    return mesh_obj


def build_draped_garment(index, x_center, width, height, fabric_mat, pin_mat):
    top_z = rope_z_at(x_center)
    mesh = bpy.data.meshes.new(f"GarmentMesh_{index}")
    obj = bpy.data.objects.new(f"Garment_{index}", mesh)
    bpy.context.collection.objects.link(obj)

    bm = bmesh.new()
    nx, nz = 10, 12
    verts = []
    phase = index * 1.37
    for iz in range(nz + 1):
        v = iz / nz  # 0 at top rope, 1 at bottom hem
        z = top_z - v * height
        row = []
        for ix in range(nx + 1):
            u = ix / nx  # 0..1 across width
            # Subtle flare & organic hem droop
            x = x_center + (u - 0.5) * width * (1.0 + 0.07 * v)
            # Soft wind-billow & vertical fabric pleat waves
            fold = 0.032 * v * math.sin(u * math.pi * 3.0 + phase)
            billow = 0.055 * math.sin(v * math.pi) * (0.6 + 0.4 * math.cos(phase))
            y = fold + billow
            row.append(bm.verts.new(Vector((x, y, z))))
        verts.append(row)

    for iz in range(nz):
        for ix in range(nx):
            bm.faces.new((verts[iz][ix], verts[iz][ix + 1], verts[iz + 1][ix + 1], verts[iz + 1][ix]))

    bm.to_mesh(mesh)
    bm.free()

    solid = obj.modifiers.new(name="Solidify", type="SOLIDIFY")
    solid.thickness = 0.018
    solid.offset = 0.0
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=solid.name)
    obj.data.materials.append(fabric_mat)

    # Two wooden clothespins at top corners
    for sign in (-0.36, 0.36):
        px = x_center + sign * width
        pz = rope_z_at(px) + 0.035
        add_beveled_beam(f"Pin_{index}_{'L' if sign < 0 else 'R'}", (px, 0.0, pz), (0.022, 0.032, 0.095), mat=pin_mat)


def main():
    clear_scene()
    wood_mat = make_pbr_mat("WeatheredCedar", (0.29, 0.22, 0.16), roughness=0.90, noise_scale=12.0, bump_strength=0.20)
    iron_mat = make_pbr_mat("RustedIron", (0.18, 0.16, 0.15), roughness=0.68, metallic=0.82, noise_scale=28.0, bump_strength=0.10)
    rope_mat = make_pbr_mat("HempRope", (0.62, 0.55, 0.42), roughness=0.95, noise_scale=42.0, bump_strength=0.22)
    pin_mat = make_pbr_mat("ClothespinWood", (0.68, 0.54, 0.36), roughness=0.82, noise_scale=22.0, bump_strength=0.08)

    build_t_post("Left", -8.0, wood_mat, iron_mat)
    build_t_post("Right", 8.0, wood_mat, iron_mat)
    build_catenary_rope(rope_mat)

    garment_specs = [
        (-5.40, 0.82, 0.96, (0.32, 0.29, 0.25)),
        (-3.25, 0.72, 0.88, (0.22, 0.27, 0.35)),
        (-1.10, 0.90, 1.05, (0.74, 0.71, 0.64)),
        (1.05, 0.76, 0.92, (0.25, 0.31, 0.24)),
        (3.20, 0.84, 0.98, (0.48, 0.38, 0.28)),
        (5.35, 0.74, 0.90, (0.40, 0.24, 0.20)),
    ]
    for idx, (gx, gw, gh, col) in enumerate(garment_specs):
        fmat = make_pbr_mat(f"Fabric_{idx}", col, roughness=0.94, noise_scale=24.0, bump_strength=0.12)
        build_draped_garment(idx, gx, gw, gh, fmat, pin_mat)

    for obj in bpy.data.objects:
        if obj.type == "MESH":
            for poly in obj.data.polygons:
                poly.use_smooth = True

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_materials="EXPORT",
        export_yup=True,
    )
    print(f"Exported {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


if __name__ == "__main__":
    main()
