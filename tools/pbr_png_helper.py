"""Reusable Blender 5.3+ PBR PNG texture & material helpers for glTF 2.0 / Godot 4.8 exports.

Why this exists:
- Blender's glTF exporter drops procedural node graphs (ShaderNodeTexNoise -> ColorRamp -> Base Color),
  leaving materials with no baseColorFactor and no baseColorTexture (pure white in Godot).
- Godot 4.8 cannot decode color JPEGs written by Blender 5.3, so all packed textures stay PNG.
"""
import math
import os
import tempfile
import bpy
import bmesh
import numpy as np

_TMP_DIR = tempfile.mkdtemp(prefix="captains_log_pbr_")


def _value_noise(h: int, w: int, freq_y: int, freq_x: int, seed: int) -> np.ndarray:
    """Tileable 2D smooth value noise in [0, 1]."""
    rng = np.random.default_rng(seed)
    grid = rng.random((freq_y, freq_x), dtype=np.float32)
    yy = np.linspace(0.0, freq_y, h, endpoint=False, dtype=np.float32)
    xx = np.linspace(0.0, freq_x, w, endpoint=False, dtype=np.float32)
    y0 = np.floor(yy).astype(np.int32) % freq_y
    x0 = np.floor(xx).astype(np.int32) % freq_x
    y1 = (y0 + 1) % freq_y
    x1 = (x0 + 1) % freq_x
    fy = yy - np.floor(yy)
    fx = xx - np.floor(xx)
    fy = fy * fy * (3.0 - 2.0 * fy)
    fx = fx * fx * (3.0 - 2.0 * fx)
    c00 = grid[y0[:, None], x0[None, :]]
    c10 = grid[y0[:, None], x1[None, :]]
    c01 = grid[y1[:, None], x0[None, :]]
    c11 = grid[y1[:, None], x1[None, :]]
    top = c00 * (1.0 - fx[None, :]) + c10 * fx[None, :]
    bot = c01 * (1.0 - fx[None, :]) + c11 * fx[None, :]
    return top * (1.0 - fy[:, None]) + bot * fy[:, None]


def fbm(size: int, base_y: int = 8, base_x: int = 8, octaves: int = 4, seed: int = 1) -> np.ndarray:
    out = np.zeros((size, size), dtype=np.float32)
    amp = 0.5
    norm = 0.0
    for i in range(octaves):
        out += amp * _value_noise(size, size, base_y * (1 << i), base_x * (1 << i), seed + i * 31)
        norm += amp
        amp *= 0.5
    return out / max(norm, 1e-6)


def height_to_normal(height: np.ndarray, strength: float = 1.6) -> np.ndarray:
    """Convert tileable height field [0, 1] into tangent-space OpenGL normal map RGBA [0, 1]."""
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nz = np.ones_like(height)
    nx = -dx
    ny = -dy
    inv = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgba = np.ones((height.shape[0], height.shape[1], 4), dtype=np.float32)
    rgba[..., 0] = np.clip(nx * inv * 0.5 + 0.5, 0.0, 1.0)
    rgba[..., 1] = np.clip(ny * inv * 0.5 + 0.5, 0.0, 1.0)
    rgba[..., 2] = np.clip(nz * inv * 0.5 + 0.5, 0.0, 1.0)
    return rgba


def pack_png(name: str, rgba: np.ndarray, is_color: bool = True):
    """Create, save as PNG, and pack a Blender image so glTF exports it cleanly for Godot 4.8."""
    h, w = rgba.shape[0], rgba.shape[1]
    im = bpy.data.images.new(name, width=w, height=h, alpha=False, is_data=not is_color)
    if is_color:
        im.colorspace_settings.name = "sRGB"
    else:
        im.colorspace_settings.name = "Non-Color"
    if rgba.shape[2] == 3:
        buf = np.ones((h, w, 4), dtype=np.float32)
        buf[..., :3] = np.clip(rgba, 0.0, 1.0)
    else:
        buf = np.clip(rgba.astype(np.float32), 0.0, 1.0)
    im.pixels.foreach_set(buf.ravel())
    im.filepath_raw = os.path.join(_TMP_DIR, f"{name}.png")
    im.file_format = "PNG"
    im.save()
    im.pack()
    return im


def make_textured_pbr_mat(
    name: str,
    albedo_rgb: np.ndarray,
    roughness: float = 0.85,
    metallic: float = 0.0,
    normal_rgba: np.ndarray | None = None,
    normal_strength: float = 0.75,
    specular: float = 0.35,
    double_sided: bool = False,
):
    """Build a glTF-export-safe Principled BSDF material backed by packed PNGs."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = not double_sided
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular

    tex_node = nt.nodes.new("ShaderNodeTexImage")
    tex_node.image = pack_png(f"{name}_albedo", albedo_rgb, is_color=True)
    nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])

    if normal_rgba is not None:
        n_tex = nt.nodes.new("ShaderNodeTexImage")
        n_tex.image = pack_png(f"{name}_normal", normal_rgba, is_color=False)
        n_map = nt.nodes.new("ShaderNodeNormalMap")
        n_map.inputs["Strength"].default_value = normal_strength
        nt.links.new(n_tex.outputs["Color"], n_map.inputs["Color"])
        nt.links.new(n_map.outputs["Normal"], bsdf.inputs["Normal"])

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_solid_pbr_mat(
    name: str,
    base_color,
    roughness: float = 0.80,
    metallic: float = 0.0,
    specular: float = 0.35,
    coat: float = 0.0,
):
    """Build a clean glTF-export-safe flat Principled BSDF material (guaranteed baseColorFactor)."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular
    if "Coat Weight" in bsdf.inputs and coat > 0.0:
        bsdf.inputs["Coat Weight"].default_value = coat
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_wood_mat(name: str, base_color, size: int = 256, roughness: float = 0.88, seed: int = 11):
    """Weathered Pacific Northwest cedar grain albedo + normal PNG."""
    n_grain = fbm(size, base_y=4, base_x=32, octaves=4, seed=seed)
    n_broad = fbm(size, base_y=4, base_x=4, octaves=3, seed=seed + 100)
    y = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]
    x = np.linspace(0.0, 1.0, size, endpoint=False)[None, :]
    rings = 0.5 + 0.5 * np.sin((x * 16.0 + n_broad * 2.4 + 0.15 * np.sin(y * math.tau * 2.0)) * math.tau)
    h = np.clip(0.55 * n_grain + 0.30 * rings + 0.15 * n_broad, 0.0, 1.0)
    shade = 0.68 + 0.52 * h
    base = np.array(base_color, dtype=np.float32)[None, None, :]
    # Subtle silver-grey weathering in low crevices
    weather = np.clip((0.38 - h) * 1.4, 0.0, 0.35)[..., None]
    rgb = base * shade[..., None] * (1.0 - weather) + np.array([0.28, 0.27, 0.25], dtype=np.float32) * weather
    return make_textured_pbr_mat(name, rgb, roughness=roughness, normal_rgba=height_to_normal(h, 2.2), normal_strength=0.75, specular=0.22)


def make_metal_mat(name: str, base_color, size: int = 256, roughness: float = 0.48, metallic: float = 0.80, rust: float = 0.15, seed: int = 23):
    """Weathered galvanized/forged metal albedo + normal PNG."""
    spangle = fbm(size, base_y=12, base_x=12, octaves=4, seed=seed)
    streaks = fbm(size, base_y=4, base_x=20, octaves=3, seed=seed + 50)
    h = np.clip(0.65 * spangle + 0.35 * streaks, 0.0, 1.0)
    base = np.array(base_color, dtype=np.float32)[None, None, :]
    rgb = base * (0.76 + 0.44 * h[..., None])
    if rust > 0.0:
        rust_mask = np.clip((streaks - (0.72 - rust * 0.5)) * 3.2, 0.0, 0.65)[..., None]
        rust_col = np.array([0.36, 0.17, 0.08], dtype=np.float32)[None, None, :]
        rgb = rgb * (1.0 - rust_mask) + rust_col * rust_mask
    return make_textured_pbr_mat(name, rgb, roughness=roughness, metallic=metallic, normal_rgba=height_to_normal(h, 1.4), normal_strength=0.55, specular=0.50)


def make_stone_mat(name: str, base_color, size: int = 256, roughness: float = 0.90, moss: float = 0.12, seed: int = 37):
    """Speckled PNW river stone or mortar albedo + normal PNG."""
    coarse = fbm(size, base_y=6, base_x=6, octaves=4, seed=seed)
    fine = fbm(size, base_y=24, base_x=24, octaves=3, seed=seed + 71)
    h = np.clip(0.65 * coarse + 0.35 * fine, 0.0, 1.0)
    base = np.array(base_color, dtype=np.float32)[None, None, :]
    rgb = base * (0.68 + 0.58 * h[..., None])
    if moss > 0.0:
        m = np.clip((coarse - (0.68 - moss * 0.4)) * 3.0, 0.0, 0.55)[..., None]
        rgb = rgb * (1.0 - m) + np.array([0.16, 0.24, 0.11], dtype=np.float32) * m
    return make_textured_pbr_mat(name, rgb, roughness=roughness, normal_rgba=height_to_normal(h, 2.8), normal_strength=0.85, specular=0.18)


def make_rope_mat(name: str, base_color=(0.56, 0.47, 0.33), size: int = 256, seed: int = 41):
    """Twisted hemp rope albedo + normal PNG."""
    y = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]
    x = np.linspace(0.0, 1.0, size, endpoint=False)[None, :]
    twist = 0.5 + 0.5 * np.sin((x * 14.0 + y * 6.0) * math.tau)
    fibers = fbm(size, base_y=24, base_x=12, octaves=3, seed=seed)
    h = np.clip(0.65 * twist + 0.35 * fibers, 0.0, 1.0)
    rgb = np.array(base_color, dtype=np.float32)[None, None, :] * (0.65 + 0.55 * h[..., None])
    return make_textured_pbr_mat(name, rgb, roughness=0.95, normal_rgba=height_to_normal(h, 2.6), normal_strength=0.85, specular=0.12)


def make_ceramic_mat(name: str, base_color, size: int = 256, roughness: float = 0.58, weather: float = 0.22, moss_bottom: float = 0.0, seed: int = 53):
    """Hand-painted weathered ceramic / matte painted concrete texture for lawn props."""
    brush = fbm(size, base_y=10, base_x=10, octaves=4, seed=seed)
    speck = fbm(size, base_y=32, base_x=32, octaves=2, seed=seed + 19)
    h = np.clip(0.70 * brush + 0.30 * speck, 0.0, 1.0)
    base = np.array(base_color, dtype=np.float32)[None, None, :]
    rgb = base * (1.0 - weather * 0.35 + weather * 0.65 * h[..., None])
    # Subtle warm dirt/terracotta edge wear
    wear = np.clip((0.30 - brush) * 2.2, 0.0, 0.25)[..., None] * weather
    rgb = rgb * (1.0 - wear) + np.array([0.46, 0.34, 0.24], dtype=np.float32) * wear
    if moss_bottom > 0.0:
        v = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]
        m = np.clip((0.35 - v) * 3.0, 0.0, 1.0) * np.clip(brush * 1.4, 0.0, 1.0) * moss_bottom
        m = m[..., None]
        rgb = rgb * (1.0 - m) + np.array([0.14, 0.22, 0.10], dtype=np.float32) * m
    return make_textured_pbr_mat(name, rgb, roughness=roughness, normal_rgba=height_to_normal(h, 1.2), normal_strength=0.45, specular=0.32)


def add_box_uvs(obj, scale: float = 1.0):
    """Assign clean world-proportion triplanar box UVs to a mesh object (overwriting primitive default UVs)."""
    me = obj.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv_layer = me.uv_layers.active.data
    sx, sy, sz = abs(obj.scale.x), abs(obj.scale.y), abs(obj.scale.z)
    for poly in me.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            x, y, z = co.x * sx, co.y * sy, co.z * sz
            if az >= ax and az >= ay:
                u, v = x * scale, y * scale
            elif ax >= ay and ax >= az:
                u, v = y * scale, z * scale
            else:
                u, v = x * scale, z * scale
            uv_layer[li].uv = (u, v)


def apply_box_uvs_all(scale: float = 1.0, skip_names=()):
    """Apply world-proportion box UVs to all mesh objects in the scene (overwriting Blender's default [0,1] primitive UVs)."""
    skip = set(skip_names)
    for obj in bpy.data.objects:
        if obj.type == "MESH" and obj.name not in skip:
            add_box_uvs(obj, scale=scale)
