"""Build Studio Blender 5.3.1 hero homestead_clothesline.glb:
weathered cedar T-posts, rusted iron eye-bolts, braided hemp catenary rope, wooden clothespins,
and 6 realistic hanging garments (flannel shirt, denim jeans, striped bath towel, olive work tee,
woven plaid dish towel, burgundy wool pullover) with baked PNG fabric textures.
"""
import math
import os
import sys
from pathlib import Path
import bpy
import bmesh
import numpy as np
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pbr_png_helper as tex

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/homestead_clothesline.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _weave(size: int, seed: int) -> np.ndarray:
    y = np.arange(size, dtype=np.float32)[:, None]
    x = np.arange(size, dtype=np.float32)[None, :]
    w = 0.5 + 0.25 * np.sin(x * math.pi * 0.5) + 0.25 * np.sin(y * math.pi * 0.5)
    n = tex.fbm(size, 10, 10, 3, seed=seed)
    return np.clip(0.55 * w + 0.45 * n, 0.0, 1.0)


def make_flannel_mat(name: str, size: int = 256):
    y = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]
    x = np.linspace(0.0, 1.0, size, endpoint=False)[None, :]
    sx = ((x * 5.0) % 1.0) < 0.5
    sy = ((y * 5.0) % 1.0) < 0.5
    red = np.array([0.48, 0.09, 0.08], dtype=np.float32)
    mid = np.array([0.24, 0.05, 0.05], dtype=np.float32)
    blk = np.array([0.07, 0.07, 0.08], dtype=np.float32)
    rgb = np.where(sx[..., None] & sy[..., None], red, np.where(sx[..., None] ^ sy[..., None], mid, blk))
    # Fine cream accent threads
    thin_x = np.abs(((x * 5.0) % 1.0) - 0.25) < 0.025
    thin_y = np.abs(((y * 5.0) % 1.0) - 0.25) < 0.025
    rgb = np.where((thin_x | thin_y)[..., None], rgb * 0.65 + np.array([0.25, 0.20, 0.16], dtype=np.float32), rgb)
    # Center button placket dark seam
    placket = np.abs(x - 0.5) < 0.032
    rgb = np.where(placket[..., None], rgb * 0.85, rgb)
    w = _weave(size, 101)
    rgb = rgb * (0.82 + 0.30 * w[..., None])
    return tex.make_textured_pbr_mat(name, rgb, roughness=0.94, normal_rgba=tex.height_to_normal(w, 1.5), normal_strength=0.65, specular=0.14)


def make_denim_mat(name: str, size: int = 256):
    y = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]
    x = np.linspace(0.0, 1.0, size, endpoint=False)[None, :]
    twill = 0.5 + 0.5 * np.sin((x * 64.0 + y * 64.0) * math.tau)
    wear = tex.fbm(size, 6, 6, 4, seed=107)
    # Faded thigh/knee whiskering
    knee_fade = np.exp(-((y - 0.52) / 0.22) ** 2) * (0.45 + 0.55 * np.exp(-((np.abs(x - 0.5) - 0.22) / 0.14) ** 2))
    indigo = np.array([0.12, 0.20, 0.34], dtype=np.float32)[None, None, :]
    fade = np.array([0.27, 0.36, 0.48], dtype=np.float32)[None, None, :]
    m = np.clip(0.28 * wear + 0.42 * knee_fade, 0.0, 0.78)[..., None]
    rgb = (indigo * (1.0 - m) + fade * m) * (0.86 + 0.24 * twill[..., None])
    # Gold waist stitching and outseam
    stitch_y = np.abs(y - 0.90) < 0.012
    stitch_x = (np.abs(x - 0.05) < 0.010) | (np.abs(x - 0.95) < 0.010) | (np.abs(x - 0.50) < 0.008)
    rgb = np.where((stitch_y | stitch_x)[..., None], np.array([0.54, 0.38, 0.14], dtype=np.float32), rgb)
    h = np.clip(0.6 * twill + 0.4 * wear, 0.0, 1.0)
    return tex.make_textured_pbr_mat(name, rgb, roughness=0.92, normal_rgba=tex.height_to_normal(h, 1.8), normal_strength=0.70, specular=0.16)


def make_striped_towel_mat(name: str, size: int = 256):
    y = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]
    terry = tex.fbm(size, 32, 32, 3, seed=113)
    cream = np.array([0.62, 0.57, 0.49], dtype=np.float32)
    navy = np.array([0.13, 0.20, 0.32], dtype=np.float32)
    rust = np.array([0.52, 0.22, 0.13], dtype=np.float32)
    rgb = np.broadcast_to(cream, (size, size, 3)).copy()
    band_navy = ((y > 0.12) & (y < 0.22)) | ((y > 0.78) & (y < 0.88)) | ((y > 0.46) & (y < 0.54))
    band_rust = ((y > 0.24) & (y < 0.28)) | ((y > 0.72) & (y < 0.76))
    rgb = np.where(band_navy[..., None], navy, rgb)
    rgb = np.where(band_rust[..., None], rust, rgb)
    rgb = rgb * (0.78 + 0.38 * terry[..., None])
    return tex.make_textured_pbr_mat(name, rgb, roughness=0.96, normal_rgba=tex.height_to_normal(terry, 2.2), normal_strength=0.80, specular=0.10)


def make_knit_mat(name: str, base_color, stripe_color=None, size: int = 256, seed: int = 127):
    y = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]
    w = _weave(size, seed)
    fold = tex.fbm(size, 4, 8, 3, seed=seed + 5)
    rgb = np.broadcast_to(np.array(base_color, dtype=np.float32), (size, size, 3)).copy()
    if stripe_color is not None:
        st = ((y * 7.0) % 1.0) < 0.18
        rgb = np.where(st[..., None], np.array(stripe_color, dtype=np.float32), rgb)
    rgb = rgb * (0.78 + 0.32 * w[..., None] + 0.12 * (fold[..., None] - 0.5))
    return tex.make_textured_pbr_mat(name, rgb, roughness=0.94, normal_rgba=tex.height_to_normal(w, 1.6), normal_strength=0.65, specular=0.14)


def make_plaid_towel_mat(name: str, size: int = 256):
    y = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]
    x = np.linspace(0.0, 1.0, size, endpoint=False)[None, :]
    ochre = np.array([0.56, 0.42, 0.18], dtype=np.float32)
    cream = np.array([0.66, 0.60, 0.48], dtype=np.float32)
    forest = np.array([0.16, 0.25, 0.16], dtype=np.float32)
    gx = ((x * 4.0) % 1.0) < 0.24
    gy = ((y * 4.0) % 1.0) < 0.24
    rgb = np.broadcast_to(cream, (size, size, 3)).copy()
    rgb = np.where((gx ^ gy)[..., None], ochre, rgb)
    rgb = np.where((gx & gy)[..., None], forest, rgb)
    w = _weave(size, 139)
    rgb = rgb * (0.80 + 0.34 * w[..., None])
    return tex.make_textured_pbr_mat(name, rgb, roughness=0.95, normal_rgba=tex.height_to_normal(w, 1.7), normal_strength=0.65, specular=0.12)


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
    tex.add_box_uvs(obj, scale=0.8)
    return obj


def build_t_post(side_name, x_pos, wood_mat, iron_mat):
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.095, depth=3.75, location=(x_pos, 0.0, 1.875))
    post = bpy.context.active_object
    post.name = f"Post_{side_name}"
    post.data.materials.append(wood_mat)
    tex.add_box_uvs(post, scale=0.8)

    add_beveled_beam(f"Crossbar_{side_name}", (x_pos, 0.0, 3.55), (0.14, 1.15, 0.12), mat=wood_mat)

    for sign in (-1.0, 1.0):
        add_beveled_beam(
            f"Brace_{side_name}_{'L' if sign < 0 else 'R'}",
            (x_pos, sign * 0.28, 3.24),
            (0.08, 0.62, 0.08),
            rotation=(sign * math.radians(42.0), 0.0, 0.0),
            mat=wood_mat,
        )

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
    tex.add_box_uvs(bolt, scale=3.0)


def rope_z_at(x_pos):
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
    tex.add_box_uvs(mesh_obj, scale=4.0)
    return mesh_obj


def add_clothespin(name, x_pos, pin_mat):
    pz = rope_z_at(x_pos) + 0.025
    add_beveled_beam(name, (x_pos, 0.0, pz), (0.022, 0.032, 0.095), mat=pin_mat)


def _cloth_patch(name, x_center, top_z, width_fn, z_fn, billow_fn, nx, nz, mat, thickness=0.016, u_range=(0.0, 1.0), v_range=(0.0, 1.0)):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    grid = []
    for iz in range(nz + 1):
        v = iz / nz
        row = []
        w_min, w_max = width_fn(v)
        for ix in range(nx + 1):
            u = ix / nx
            x = x_center + w_min + (w_max - w_min) * u
            z = top_z + z_fn(u, v)
            y = billow_fn(u, v)
            row.append(bm.verts.new(Vector((x, y, z))))
        grid.append(row)
    for iz in range(nz):
        for ix in range(nx):
            f = bm.faces.new((grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]))
            uvs = (
                (u_range[0] + (u_range[1] - u_range[0]) * (ix / nx), v_range[1] - (v_range[1] - v_range[0]) * (iz / nz)),
                (u_range[0] + (u_range[1] - u_range[0]) * ((ix + 1) / nx), v_range[1] - (v_range[1] - v_range[0]) * (iz / nz)),
                (u_range[0] + (u_range[1] - u_range[0]) * ((ix + 1) / nx), v_range[1] - (v_range[1] - v_range[0]) * ((iz + 1) / nz)),
                (u_range[0] + (u_range[1] - u_range[0]) * (ix / nx), v_range[1] - (v_range[1] - v_range[0]) * ((iz + 1) / nz)),
            )
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()

    solid = obj.modifiers.new(name="Solidify", type="SOLIDIFY")
    solid.thickness = thickness
    solid.offset = 0.0
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=solid.name)
    obj.data.materials.append(mat)
    return obj


def build_shirt(name, x_center, body_w, body_h, sleeve_len, long_sleeve, phase, fabric_mat, pin_mat):
    """Hanging collared shirt/pullover with distinct torso, neckline dip, and draped sleeves."""
    top_z = rope_z_at(x_center)

    def torso_w(v):
        half = body_w * 0.5 * (1.0 - 0.05 * math.sin(v * math.pi) + 0.05 * v)
        return (-half, half)

    def torso_z(u, v):
        # Curved neckline scoop at top center, subtle rounded shirt-tail hem at bottom
        neck = -0.075 * math.exp(-((u - 0.5) / 0.14) ** 2) * (1.0 - v) ** 2
        hem = -0.05 * math.sin(u * math.pi) * (v ** 2)
        return -v * body_h + neck + hem

    def torso_y(u, v):
        pleat = 0.030 * v * math.sin(u * math.pi * 3.0 + phase)
        billow = 0.065 * math.sin(v * math.pi) * (0.65 + 0.35 * math.cos(phase))
        return pleat + billow

    _cloth_patch(f"{name}_Torso", x_center, top_z, torso_w, torso_z, torso_y, 10, 10, fabric_mat, thickness=0.022)

    # Two hanging sleeves drooping organically down from the shoulders
    for side in (-1.0, 1.0):
        sh_x = x_center + side * (body_w * 0.48)
        sh_z = rope_z_at(sh_x) - 0.03
        sw_top = 0.19 if long_sleeve else 0.18
        sw_bot = 0.11 if long_sleeve else 0.15
        angle = 0.36 if long_sleeve else 0.58

        def sl_w(v, side=side, sw_top=sw_top, sw_bot=sw_bot, angle=angle):
            out = side * (v * sleeve_len * math.sin(angle))
            half = 0.5 * (sw_top * (1.0 - v) + sw_bot * v)
            return (out - half, out + half)

        def sl_z(u, v, sleeve_len=sleeve_len, angle=angle):
            return -v * sleeve_len * math.cos(angle) - 0.02 * math.sin(v * math.pi)

        def sl_y(u, v, side=side):
            return 0.045 * math.sin(v * math.pi) + 0.018 * math.sin(u * math.pi * 2.0 + side + phase)

        _cloth_patch(
            f"{name}_Sleeve_{'L' if side < 0 else 'R'}",
            sh_x,
            sh_z,
            sl_w,
            sl_z,
            sl_y,
            6,
            8,
            fabric_mat,
            thickness=0.020,
            u_range=(0.0, 0.45),
            v_range=(0.2, 0.9),
        )

    add_clothespin(f"{name}_PinL", x_center - body_w * 0.34, pin_mat)
    add_clothespin(f"{name}_PinR", x_center + body_w * 0.34, pin_mat)


def build_jeans(name, x_center, waist_w, total_h, phase, denim_mat, pin_mat):
    """Hanging denim jeans with waistband/hips and two distinct separated pant legs."""
    top_z = rope_z_at(x_center)
    hip_h = total_h * 0.32
    leg_h = total_h * 0.72

    def hip_w(v):
        half = waist_w * 0.5 * (1.0 + 0.08 * v)
        return (-half, half)

    def hip_z(u, v):
        return -v * hip_h

    def hip_y(u, v):
        return 0.022 * math.sin(u * math.pi * 2.0 + phase) + 0.03 * v

    _cloth_patch(f"{name}_Hips", x_center, top_z, hip_w, hip_z, hip_y, 8, 5, denim_mat, thickness=0.028, v_range=(0.68, 1.0))

    # Two distinct pant legs with a visible center gap
    for side in (-1.0, 1.0):
        lx = x_center + side * (waist_w * 0.27)
        leg_top_z = top_z - hip_h + 0.03

        def leg_w(v, side=side):
            drift = side * 0.035 * v
            half = waist_w * (0.255 * (1.0 - v) + 0.205 * v)
            return (drift - half, drift + half)

        def leg_z(u, v):
            return -v * leg_h

        def leg_y(u, v, side=side):
            return 0.03 + 0.055 * math.sin(v * math.pi) * (0.7 + 0.3 * side) + 0.020 * v * math.sin(u * math.pi * 2.0 + phase)

        u0, u1 = (0.0, 0.48) if side < 0 else (0.52, 1.0)
        _cloth_patch(
            f"{name}_Leg_{'L' if side < 0 else 'R'}",
            lx,
            leg_top_z,
            leg_w,
            leg_z,
            leg_y,
            6,
            9,
            denim_mat,
            thickness=0.026,
            u_range=(u0, u1),
            v_range=(0.0, 0.70),
        )

    add_clothespin(f"{name}_PinL", x_center - waist_w * 0.38, pin_mat)
    add_clothespin(f"{name}_PinR", x_center + waist_w * 0.38, pin_mat)


def build_folded_towel(name, x_center, width, height, phase, towel_mat, pin_mat):
    """Draped bath or kitchen towel folded over the clothesline (front & back panels)."""
    top_z = rope_z_at(x_center)
    for layer, y_off, h_scale in (("Front", 0.020, 1.0), ("Back", -0.020, 0.90)):
        def tw_w(v):
            half = width * 0.5 * (1.0 + 0.04 * v)
            return (-half, half)

        def tw_z(u, v, h_scale=h_scale):
            return -v * height * h_scale - 0.015 * math.sin(u * math.pi) * v

        def tw_y(u, v, y_off=y_off):
            fold = 0.026 * v * math.sin(u * math.pi * 3.0 + phase)
            billow = 0.048 * math.sin(v * math.pi) * (0.65 + 0.35 * math.cos(phase))
            return y_off * (0.3 + 0.7 * v) + fold + billow

        _cloth_patch(f"{name}_{layer}", x_center, top_z, tw_w, tw_z, tw_y, 8, 9, towel_mat, thickness=0.014)

    add_clothespin(f"{name}_PinL", x_center - width * 0.35, pin_mat)
    add_clothespin(f"{name}_PinR", x_center + width * 0.35, pin_mat)


def main():
    clear_scene()
    wood_mat = tex.make_wood_mat("WeatheredCedar", (0.30, 0.22, 0.15), roughness=0.90, seed=11)
    iron_mat = tex.make_metal_mat("RustedIron", (0.18, 0.16, 0.15), roughness=0.68, metallic=0.82, rust=0.25, seed=21)
    rope_mat = tex.make_rope_mat("HempRope", (0.55, 0.46, 0.33), seed=31)
    pin_mat = tex.make_wood_mat("ClothespinWood", (0.62, 0.48, 0.32), size=128, roughness=0.82, seed=41)

    flannel_mat = make_flannel_mat("FlannelShirt")
    denim_mat = make_denim_mat("DenimJeans")
    towel_mat = make_striped_towel_mat("StripedBathTowel")
    olive_mat = make_knit_mat("OliveWorkTee", (0.21, 0.27, 0.18), seed=151)
    plaid_towel_mat = make_plaid_towel_mat("PlaidKitchenTowel")
    sweater_mat = make_knit_mat("BurgundySweater", (0.34, 0.14, 0.14), stripe_color=(0.50, 0.42, 0.32), seed=163)

    build_t_post("Left", -8.0, wood_mat, iron_mat)
    build_t_post("Right", 8.0, wood_mat, iron_mat)
    build_catenary_rope(rope_mat)

    # 6 distinct PNW homestead garments (replacing 6 plain white sheets)
    build_shirt("Flannel", -5.55, 0.62, 0.84, 0.62, True, 0.4, flannel_mat, pin_mat)
    build_jeans("Jeans", -3.30, 0.56, 1.10, 1.7, denim_mat, pin_mat)
    build_folded_towel("BathTowel", -1.10, 0.72, 0.96, 2.9, towel_mat, pin_mat)
    build_shirt("OliveTee", 1.15, 0.58, 0.78, 0.28, False, 4.1, olive_mat, pin_mat)
    build_folded_towel("DishTowel", 3.25, 0.54, 0.72, 5.2, plaid_towel_mat, pin_mat)
    build_shirt("Sweater", 5.45, 0.64, 0.86, 0.60, True, 6.4, sweater_mat, pin_mat)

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
        export_image_format="AUTO",
        export_yup=True,
    )
    print(f"Exported {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


if __name__ == "__main__":
    main()
