"""Build Studio Blender 5.3.1 hero PNW Red-Tailed Hawk:
valley_hawk_body.glb, valley_hawk_wing_l.glb, valley_hawk_wing_r.glb.

Anatomical lofted raptor body, hooked yellow/slate beak, brow ridge, fanned russet red tail with
subterminal dark band, cambered airfoil wings with 7 splayed primary flight feathers, and baked
PNG plumage textures (barred dark brown back, pale mottled underwing with dark patagial bars).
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

OUT_DIR = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_body_plumage_mat(name: str, size: int = 256):
    """Dorsal dark chocolate brown feathers (v > 0.5) & warm cream speckled belly band (v <= 0.5)."""
    v = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]  # 0=belly, 1=back
    u = np.linspace(0.0, 1.0, size, endpoint=False)[None, :]  # 0=tail, 1=head
    barbs = tex.fbm(size, 28, 12, 3, seed=201)
    speck = tex.fbm(size, 18, 18, 3, seed=209)

    dark_back = np.array([0.21, 0.14, 0.09], dtype=np.float32)
    buff_edge = np.array([0.42, 0.30, 0.19], dtype=np.float32)
    cream = np.array([0.74, 0.67, 0.55], dtype=np.float32)
    chest_streak = np.array([0.28, 0.19, 0.12], dtype=np.float32)

    # Scalloped back feather pattern
    scallop = 0.5 + 0.5 * np.sin((u * 14.0 + 0.4 * np.sin(v * 24.0 * math.pi)) * math.tau)
    back_col = dark_back * (1.0 - 0.35 * scallop[..., None]) + buff_edge * (0.35 * scallop[..., None])

    # Cream chest with iconic dark belly-band streaks around u = 0.30..0.58
    band = np.exp(-((u - 0.44) / 0.15) ** 2) * np.clip((speck - 0.42) * 3.5, 0.0, 1.0)
    belly_col = cream * (1.0 - 0.72 * band[..., None]) + chest_streak * (0.72 * band[..., None])

    # Smooth transition along flanks (v ~ 0.46)
    back_mix = np.clip((v - 0.36) / 0.22, 0.0, 1.0)[..., None]
    # Dark brown head hood near u > 0.78
    hood = np.clip((u - 0.76) / 0.14, 0.0, 1.0)[..., None]
    rgb = belly_col * (1.0 - back_mix) + back_col * back_mix
    rgb = rgb * (1.0 - hood * 0.75) + dark_back * (hood * 0.75)
    rgb *= 0.84 + 0.28 * barbs[..., None]
    return tex.make_textured_pbr_mat(name, rgb, roughness=0.86, normal_rgba=tex.height_to_normal(barbs, 1.6), normal_strength=0.60, specular=0.18)


def make_tail_plumage_mat(name: str, size: int = 256):
    """Brick-red / russet Red-Tailed Hawk tail with central rachis shafts & dark subterminal band."""
    v = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]  # 0=base, 1=tip
    u = np.linspace(0.0, 1.0, size, endpoint=False)[None, :]  # across feather width
    barbs = tex.fbm(size, 24, 16, 3, seed=215)
    russet = np.array([0.56, 0.21, 0.10], dtype=np.float32)
    dark_band = np.array([0.11, 0.07, 0.05], dtype=np.float32)
    pale_tip = np.array([0.72, 0.56, 0.42], dtype=np.float32)
    rgb = np.broadcast_to(russet, (size, size, 3)).copy()
    # Subtle dark barring
    bars = (0.5 + 0.5 * np.sin(v * 9.0 * math.tau)) * 0.15
    rgb *= (1.0 - bars[..., None])
    # Iconic subterminal dark band near v=0.82..0.92 and pale tip v>0.93
    sub = np.clip(1.0 - np.abs(v - 0.86) / 0.055, 0.0, 1.0)[..., None]
    tip = np.clip((v - 0.92) / 0.05, 0.0, 1.0)[..., None]
    rgb = rgb * (1.0 - sub * 0.85) + dark_band * (sub * 0.85)
    rgb = rgb * (1.0 - tip * 0.70) + pale_tip * (tip * 0.70)
    # Central dark shaft
    shaft = (np.abs(u - 0.5) < 0.03)[..., None]
    rgb = np.where(shaft, dark_band * 1.2, rgb)
    rgb *= 0.85 + 0.26 * barbs[..., None]
    return tex.make_textured_pbr_mat(name, rgb, roughness=0.84, normal_rgba=tex.height_to_normal(barbs, 1.4), normal_strength=0.55, specular=0.18)


def make_wing_plumage_mat(name: str, size: int = 256):
    """Upper wing: dark brown barred coverts (v > 0.5); underwing: cream with dark patagial bar & dark trailing edge (v <= 0.5)."""
    v = np.linspace(0.0, 1.0, size, endpoint=False)[:, None]  # 0..0.5 underwing, 0.5..1.0 upperwing
    u = np.linspace(0.0, 1.0, size, endpoint=False)[None, :]  # 0=shoulder, 1=wingtip
    barbs = tex.fbm(size, 26, 20, 3, seed=227)

    upper_dark = np.array([0.20, 0.13, 0.08], dtype=np.float32)
    upper_mid = np.array([0.36, 0.25, 0.16], dtype=np.float32)
    tip_black = np.array([0.09, 0.07, 0.06], dtype=np.float32)
    under_cream = np.array([0.76, 0.70, 0.58], dtype=np.float32)

    # Upper wing barring
    bar_u = 0.5 + 0.5 * np.sin((u * 10.0 + v * 6.0) * math.tau)
    upper = upper_dark * (1.0 - 0.45 * bar_u[..., None]) + upper_mid * (0.45 * bar_u[..., None])

    # Underwing: pale cream with iconic dark patagial bar near leading edge (v~0.42..0.50, u~0.15..0.55)
    under_local_v = np.clip(v / 0.5, 0.0, 1.0)  # 0=trailing edge, 1=leading edge
    patagial = ((under_local_v > 0.76) & (u > 0.10) & (u < 0.58)).astype(np.float32)[..., None]
    trail_edge = np.clip((0.18 - under_local_v) / 0.18, 0.0, 1.0)[..., None]
    under = under_cream * (1.0 - 0.78 * patagial) + upper_dark * (0.78 * patagial)
    under = under * (1.0 - 0.55 * trail_edge) + upper_dark * (0.55 * trail_edge)

    is_upper = (v >= 0.5)[..., None]
    rgb = np.where(is_upper, upper, under)

    # Dark primary wingtips near u > 0.75
    tip_mix = np.clip((u - 0.74) / 0.20, 0.0, 1.0)[..., None]
    rgb = rgb * (1.0 - tip_mix * 0.75) + tip_black * (tip_mix * 0.75)
    rgb *= 0.84 + 0.28 * barbs[..., None]
    return tex.make_textured_pbr_mat(name, rgb, roughness=0.86, normal_rgba=tex.height_to_normal(barbs, 1.6), normal_strength=0.60, specular=0.18)


def add_lofted_tube(name, stations, segs, mat, uv_mode="body"):
    """Loft a smooth closed tube through stations: list of (center_vec, rx, rz, u_coord)."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    rings = []
    for c, rx, rz, u_val in stations:
        ring = []
        for s in range(segs):
            ang = (s / segs) * math.tau
            # ang=0 -> +Z (back), ang=pi -> -Z (belly)
            vx = c.x + math.sin(ang) * rx
            vz = c.z + math.cos(ang) * rz
            ring.append(bm.verts.new(Vector((vx, c.y, vz))))
        rings.append((ring, u_val))

    for ri in range(len(rings) - 1):
        r0, u0 = rings[ri]
        r1, u1 = rings[ri + 1]
        for s in range(segs):
            s2 = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[s2], r1[s2], r1[s]))
            # v = 1 on top (+Z), 0 on bottom (-Z)
            v0 = 0.5 + 0.5 * math.cos((s / segs) * math.tau)
            v1 = 0.5 + 0.5 * math.cos(((s2) / segs) * math.tau)
            uvs = ((u0, v0), (u0, v1), (u1, v1), (u1, v0))
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv

    # Cap ends
    for idx, rev in ((0, True), (-1, False)):
        ring, u_val = rings[idx]
        verts = list(reversed(ring)) if rev else ring
        f = bm.faces.new(verts)
        for loop in f.loops:
            loop[uv_layer].uv = (u_val, 0.5)

    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def add_feather_card(name, length, width, thickness, loc, rot, mat, camber=0.012, u_range=(0.0, 1.0), v_range=(0.0, 1.0)):
    """Sculpted tapered feather blade with smooth airfoil camber and clean UVs (u across, v base->tip)."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    # Build along -Y (tail) or +X (primary) in local space: local +Y is base->tip (0..length), local X is width
    ny, nx = 5, 2
    grid = []
    for iy in range(ny + 1):
        v = iy / ny
        w_prof = width * math.sin(max(0.08, v) * math.pi * 0.88 + 0.12)
        y_pos = v * length
        z_arch = camber * math.sin(v * math.pi)
        row = []
        for ix in range(nx + 1):
            u = ix / nx
            x_pos = (u - 0.5) * w_prof
            z_off = z_arch - 0.004 * abs(u - 0.5)
            row.append(bm.verts.new(Vector((x_pos, y_pos, z_off))))
        grid.append(row)
    for iy in range(ny):
        for ix in range(nx):
            f = bm.faces.new((grid[iy][ix], grid[iy][ix + 1], grid[iy + 1][ix + 1], grid[iy + 1][ix]))
            u0 = u_range[0] + (u_range[1] - u_range[0]) * (ix / nx)
            u1 = u_range[0] + (u_range[1] - u_range[0]) * ((ix + 1) / nx)
            v0 = v_range[0] + (v_range[1] - v_range[0]) * (iy / ny)
            v1 = v_range[0] + (v_range[1] - v_range[0]) * ((iy + 1) / ny)
            uvs = ((u0, v0), (u1, v0), (u1, v1), (u0, v1))
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.rotation_euler = rot
    solid = obj.modifiers.new("Solidify", "SOLIDIFY")
    solid.thickness = thickness
    solid.offset = 0.0
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=solid.name)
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
        export_image_format="AUTO",
    )
    print(f"EXPORTED: {path} ({os.path.getsize(path)} bytes)")


def build_body():
    clear_scene()
    body_mat = make_body_plumage_mat("HawkPlumage")
    tail_mat = make_tail_plumage_mat("HawkRussetTail")
    cere_mat = tex.make_solid_pbr_mat("HawkCereYellow", (0.82, 0.64, 0.14), roughness=0.40)
    beak_mat = tex.make_solid_pbr_mat("HawkBeakSlate", (0.14, 0.14, 0.16), roughness=0.28, metallic=0.10)
    eye_mat = tex.make_solid_pbr_mat("HawkEye", (0.04, 0.03, 0.02), roughness=0.12)
    talon_mat = tex.make_solid_pbr_mat("HawkFeetYellow", (0.76, 0.58, 0.16), roughness=0.52)

    # Blender +Y = Godot -Z (forward in look_at), Blender -Y = Godot +Z (tail)
    stations = [
        (Vector((0.0, -0.34, 0.01)), 0.030, 0.022, 0.02),  # tail root
        (Vector((0.0, -0.22, 0.00)), 0.072, 0.060, 0.18),  # lower rump
        (Vector((0.0, -0.06, -0.01)), 0.122, 0.105, 0.40), # mid belly
        (Vector((0.0,  0.10, -0.015)), 0.140, 0.120, 0.60),# broad raptor chest
        (Vector((0.0,  0.23, 0.005)), 0.102, 0.095, 0.74), # shoulders / neck base
        (Vector((0.0,  0.32, 0.025)), 0.072, 0.072, 0.84), # neck
        (Vector((0.0,  0.40, 0.042)), 0.076, 0.074, 0.92), # skull / brow
        (Vector((0.0,  0.47, 0.036)), 0.048, 0.046, 0.98), # forehead into cere
    ]
    add_lofted_tube("HawkBody", stations, segs=16, mat=body_mat)

    # Yellow cere + hooked dark slate raptor beak
    cere_stations = [
        (Vector((0.0, 0.455, 0.036)), 0.040, 0.034, 0.0),
        (Vector((0.0, 0.495, 0.030)), 0.028, 0.028, 1.0),
    ]
    add_lofted_tube("HawkCere", cere_stations, segs=10, mat=cere_mat)

    beak_stations = [
        (Vector((0.0, 0.490, 0.030)), 0.026, 0.026, 0.0),
        (Vector((0.0, 0.535, 0.022)), 0.016, 0.020, 0.5),
        (Vector((0.0, 0.562, 0.002)), 0.007, 0.012, 0.85),
        (Vector((0.0, 0.568, -0.018)), 0.002, 0.004, 1.0),
    ]
    add_lofted_tube("HawkBeak", beak_stations, segs=10, mat=beak_mat)

    # Glossy dark eyes under raptor brow
    for sx in (-1, 1):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=0.017, location=(sx * 0.056, 0.425, 0.056))
        eye = bpy.context.active_object
        eye.name = f"Eye_{sx}"
        eye.data.materials.append(eye_mat)
        for p in eye.data.polygons:
            p.use_smooth = True

    # Tucked talons underneath tail base
    for sx in (-1, 1):
        t_st = [
            (Vector((sx * 0.045, -0.06, -0.095)), 0.026, 0.022, 0.0),
            (Vector((sx * 0.040, -0.18, -0.088)), 0.016, 0.015, 0.6),
            (Vector((sx * 0.038, -0.24, -0.082)), 0.022, 0.014, 1.0),
        ]
        add_lofted_tube(f"Talon_{sx}", t_st, segs=8, mat=talon_mat)

    # 9 overlapping fanned Red-Tailed Hawk tail feathers (pointed along -Y)
    for i in range(-4, 5):
        yaw = math.radians(i * 7.8)
        f_len = 0.40 - abs(i) * 0.014
        add_feather_card(
            f"TailFeather_{i}",
            length=f_len,
            width=0.088,
            thickness=0.012,
            loc=(i * 0.010, -0.30, 0.008 - abs(i) * 0.002),
            rot=(math.radians(-4), 0.0, math.pi + yaw),
            mat=tail_mat,
            camber=0.014,
        )

    export_glb("valley_hawk_body.glb")


def build_wing(side: int):
    """Build cambered airfoil hawk wing with swept wrist and 7 splayed primary flight feathers.
    side = -1 for left wing (-X), +1 for right wing (+X). Shoulder pivot at origin.
    """
    clear_scene()
    wing_mat = make_wing_plumage_mat("HawkWingPlumage")

    # Lofted cambered airfoil span from shoulder (x=0) to wrist (x=0.45) to outer hand (x=0.86)
    span_stations = [
        # (x_dist, y_lead, chord, thickness, z_dihedral, u)
        (0.00,  0.14, 0.34, 0.052, 0.000, 0.00),
        (0.16,  0.17, 0.36, 0.046, 0.014, 0.16),
        (0.34,  0.19, 0.35, 0.038, 0.026, 0.34),  # forward-swept wrist
        (0.54,  0.16, 0.31, 0.028, 0.030, 0.54),
        (0.72,  0.09, 0.24, 0.018, 0.026, 0.72),
        (0.86, -0.01, 0.14, 0.011, 0.020, 0.86),
    ]
    # Airfoil profile points around cross-section: (chord_frac, z_frac, v_uv)
    # chord_frac: 0=leading edge, 1=trailing edge; v_uv >= 0.5 upper, < 0.5 lower
    profile = [
        (0.00,  0.00, 0.50),  # leading edge
        (0.14,  0.52, 0.65),
        (0.36,  0.58, 0.78),
        (0.68,  0.34, 0.90),
        (1.00, -0.06, 0.99),  # trailing edge (upper)
        (0.68, -0.14, 0.12),
        (0.32, -0.22, 0.26),
        (0.10, -0.18, 0.40),
    ]

    mesh = bpy.data.meshes.new("WingAirfoil")
    obj = bpy.data.objects.new("WingAirfoil", mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    rings = []
    for x_d, y_lead, chord, thick, z_dih, u_val in span_stations:
        ring = []
        for cf, zf, _v in profile:
            vx = side * x_d
            vy = y_lead - cf * chord
            vz = z_dih + zf * thick
            ring.append(bm.verts.new(Vector((vx, vy, vz))))
        rings.append((ring, u_val))

    n_p = len(profile)
    for ri in range(len(rings) - 1):
        r0, u0 = rings[ri]
        r1, u1 = rings[ri + 1]
        for pi in range(n_p):
            p2 = (pi + 1) % n_p
            verts = (r0[pi], r0[p2], r1[p2], r1[pi]) if side > 0 else (r0[p2], r0[pi], r1[pi], r1[p2])
            f = bm.faces.new(verts)
            v0, v1 = profile[pi][2], profile[p2][2]
            uvs = ((u0, v0), (u0, v1), (u1, v1), (u1, v0)) if side > 0 else ((u0, v1), (u0, v0), (u1, v0), (u1, v1))
            for loop, uv in zip(f.loops, uvs):
                loop[uv_layer].uv = uv

    # Close root and tip
    for idx, flip in ((0, side > 0), (-1, side < 0)):
        ring, u_val = rings[idx]
        f = bm.faces.new(list(reversed(ring)) if flip else ring)
        for loop in f.loops:
            loop[uv_layer].uv = (u_val, 0.75)

    bm.to_mesh(mesh)
    bm.free()
    obj.data.materials.append(wing_mat)
    for p in obj.data.polygons:
        p.use_smooth = True

    # 7 distinct splayed primary flight feathers (iconic soaring hawk "fingers")
    for i in range(7):
        frac = i / 6.0
        px = side * (0.76 + (1.0 - abs(frac - 0.35)) * 0.08)
        py = 0.04 - frac * 0.16
        pz = 0.024 + (1.0 - frac) * 0.018
        f_len = 0.34 - abs(frac - 0.35) * 0.12
        # Local +Y is feather length; rotate into +/-X outward + swept back
        yaw_deg = (-90.0 + (-6.0 - frac * 42.0)) * side
        up_tip = math.radians((8.0 - frac * 5.0) * side)
        add_feather_card(
            f"Primary_{i}",
            length=f_len,
            width=0.056 - frac * 0.008,
            thickness=0.009,
            loc=(px, py, pz),
            rot=(math.radians(2.0), up_tip, math.radians(yaw_deg)),
            mat=wing_mat,
            camber=0.010,
            u_range=(0.74, 0.99),
            v_range=(0.64, 0.96),
        )

    export_glb("valley_hawk_wing_l.glb" if side < 0 else "valley_hawk_wing_r.glb")


if __name__ == "__main__":
    build_body()
    build_wing(-1)
    build_wing(1)
