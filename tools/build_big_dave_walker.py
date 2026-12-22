"""Build bbq_big_dave.glb: a realistic, rigged Big Dave with a recorded walk and idle.

Run:  blender -b --python tools/build_big_dave_walker.py -- <rocketbox_dir> <out.glb>
<rocketbox_dir> holds man.fbx, anim/*.fbx and tex/*.png of the Microsoft Rocketbox man m003
(MIT, see assets/models/bbq_big_dave.LICENSE.txt). The belly, red shirt, apron and cap are made here.
"""
import math
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree

SRC, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
TMP = tempfile.mkdtemp()
IDLE_START, IDLE_LEN, SEAM = 60, 180, 20


def armature():
    return next(o for o in bpy.data.objects if o.type == "ARMATURE")


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=os.path.join(SRC, path))
    return armature()


# ---------- recorded clips, as world rotations per bone plus the hip position ----------
arm = load("man.fbx")
NAMES = [b.name for b in arm.data.bones]
PARENT = {b.name: b.parent.name if b.parent else None for b in arm.data.bones}
ROOT = NAMES[0]


def sample(a, frame):
    bpy.context.scene.frame_set(frame)
    out = {}
    for n in NAMES:
        m = a.matrix_world @ a.pose.bones[n].matrix
        out[n] = (m.to_quaternion(), m.translation.copy())
    return out


rest = sample(arm, 1)
OFFSET = {n: rest[PARENT[n]][0].inverted() @ (rest[n][1] - rest[PARENT[n]][1]) if PARENT[n] else Vector() for n in NAMES}


def clip(name):
    a = load("anim/%s.fbx" % name)
    act = next(x for x in bpy.data.actions if x.name.startswith("Bip01|"))
    first, last = (int(v) for v in act.frame_range)
    frames = []
    for f in range(first, last + 1):
        s = sample(a, f)
        frames.append((s[ROOT][1], {n: s[n][0] for n in NAMES}))
    return frames


def mix(p, q, t):
    rot = {}
    for n in NAMES:
        b = q[1][n] if p[1][n].dot(q[1][n]) >= 0 else -q[1][n]
        rot[n] = p[1][n].slerp(b, t)
    return (p[0].lerp(q[0], t), rot)


def moved(p, dx, dy):
    return (p[0] + Vector((dx, dy, 0)), p[1])


def positions(p):
    out = {ROOT: p[0]}
    for n in NAMES[1:]:
        out[n] = out[PARENT[n]] + p[1][PARENT[n]] @ OFFSET[n]
    return out


walk = clip("m_walk_neutral_01")
steps = len(walk) - 1
stride = walk[0][0].y - walk[steps][0].y  # he walks toward -Y
x0 = sum(p[0].x for p in walk[:steps]) / steps
walk = [moved(p, -x0, i * stride / steps - walk[0][0].y) for i, p in enumerate(walk)]
walk[steps] = walk[0]

raw = clip("m_idle_angry_01")[IDLE_START:IDLE_START + IDLE_LEN + SEAM]
c = sum((p[0] for p in raw), Vector()) / len(raw)
raw = [moved(p, -c.x, -c.y) for p in raw]
idle = [mix(raw[IDLE_LEN + i], raw[i], i / SEAM) if i < SEAM else raw[i] for i in range(IDLE_LEN)]
idle.append(idle[0])
print("walk stride %.3f m in %d frames" % (stride, steps))

# ---------- the body ----------
arm = load("man.fbx")
bpy.context.scene.frame_set(1)
body = next(o for o in bpy.data.objects if o.type == "MESH")
for o in list(bpy.data.objects):
    if o.type == "EMPTY":
        bpy.data.objects.remove(o)
W, WI = body.matrix_world.copy(), body.matrix_world.inverted()
groups = {g.index: g.name for g in body.vertex_groups}


def weights(v):
    return {groups[g.group]: g.weight for g in v.groups if g.weight > 0.001}


def share(w, keys):
    return sum(x for n, x in w.items() if any(k in n for k in keys))


for v in body.data.vertices:
    p = W @ v.co
    t = share(weights(v), ("Spine", "Pelvis", "Thigh"))
    if t > 0 and 0.80 < p.z < 1.45:
        k = math.exp(-((p.z - 1.06) / 0.15) ** 2) * t
        front = max(0.0, min(1.0, (0.06 - p.y) / 0.16))
        p.x *= 1.0 + 0.16 * k
        p.y -= 0.115 * k * front * math.cos(min(1.0, abs(p.x) / 0.24) * math.pi / 2)
        v.co = WI @ p
body.data.update()

verts = [W @ v.co for v in body.data.vertices]
vweights = [weights(v) for v in body.data.vertices]
polys = [tuple(p.vertices) for p in body.data.polygons]
matname = [m.name for m in body.data.materials]
torso_faces = [f for f in polys if all(share(vweights[i], ("Spine", "Pelvis", "Thigh", "Clavicle", "Neck")) > 0.5 for i in f)]
torso = BVHTree.FromPolygons(verts, torso_faces)
head_faces = [f for f in polys if all(share(vweights[i], ("Head", "Lid", "Brow", "Eye")) > 0.5 for i in f)]
head = BVHTree.FromPolygons(verts, head_faces)


def body_weights(p):
    loc, _, face, _ = torso.find_nearest(p)
    acc = {}
    for i in torso_faces[face]:
        k = 1.0 / (1e-4 + (verts[i] - loc).length)
        for n, x in vweights[i].items():
            acc[n] = acc.get(n, 0.0) + x * k
    top = sorted(acc.items(), key=lambda kv: -kv[1])[:4]
    s = sum(x for _, x in top)
    return {n: x / s for n, x in top}


def cloth(name, grid, weigh, mat, thickness=0.006):
    """A skinned sheet from a grid of world points."""
    rows, cols = len(grid), len(grid[0])
    me = bpy.data.meshes.new(name)
    pts = [p for r in grid for p in r]
    faces = [(r * cols + c, r * cols + c + 1, (r + 1) * cols + c + 1, (r + 1) * cols + c) for r in range(rows - 1) for c in range(cols - 1)]
    me.from_pydata([tuple(WI @ p) for p in pts], [], faces)
    uv = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        for li in poly.loop_indices:
            i = me.loops[li].vertex_index
            uv.data[li].uv = ((i % cols) / (cols - 1), (i // cols) / (rows - 1))
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    ob.matrix_world = W
    me.materials.append(mat)
    for i, p in enumerate(pts):
        for n, x in weigh(p).items():
            (ob.vertex_groups.get(n) or ob.vertex_groups.new(name=n)).add([i], x, "REPLACE")
    bpy.context.view_layer.objects.active = ob
    s = ob.modifiers.new("Solid", "SOLIDIFY")
    s.thickness = thickness / W.to_scale().x
    s.offset = 0
    bpy.ops.object.modifier_apply(modifier="Solid")
    for poly in me.polygons:
        poly.use_smooth = True
    return ob


# ---------- materials ----------
def image(path, size, alpha=False):
    im = bpy.data.images.load(path)
    im.scale(size, size)
    px = np.empty(size * size * 4, dtype=np.float32)
    im.pixels.foreach_get(px)
    return im, px.reshape(size, size, 4)


def saved(name, px, colour=True, alpha=False):
    size = px.shape[0]
    im = bpy.data.images.new(name, size, size, alpha=alpha, is_data=not colour)
    im.pixels.foreach_set(px.astype(np.float32).ravel())
    im.filepath_raw = os.path.join(TMP, name + ".png")
    im.file_format = "PNG"
    im.save()
    im.pack()
    return im


def material(name, colour=None, tex=None, normal=None, rough=0.8, clip_alpha=False, spec=0.3):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = rough
    b.inputs["Specular IOR Level"].default_value = spec
    if colour:
        b.inputs["Base Color"].default_value = (*colour, 1)
    if tex:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = tex
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
        if clip_alpha:
            r = nt.nodes.new("ShaderNodeMath")
            r.operation = "ROUND"
            nt.links.new(t.outputs["Alpha"], r.inputs[0])
            nt.links.new(r.outputs[0], b.inputs["Alpha"])
    if normal:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = normal
        t.image.colorspace_settings.name = "Non-Color"
        n = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(t.outputs["Color"], n.inputs["Color"])
        nt.links.new(n.outputs["Normal"], b.inputs["Normal"])
    m.use_backface_culling = not clip_alpha
    return m


T = os.path.join(SRC, "tex", "m003_%s.png")
_, bodypx = image(T % "body_color", 1024)
# Paint only the jumper red: fill the texture triangles of faces moved by the spine or arms, not hands or neck.
mask = np.zeros((1024, 1024), bool)
skin = np.zeros((1024, 1024), bool)  # hands share the texture, so they must never turn red
uvs = body.data.uv_layers.active.data
for poly in body.data.polygons:
    if "body" not in matname[poly.material_index]:
        continue
    w = {}
    for i in poly.vertices:
        for n, x in vweights[i].items():
            w[n] = w.get(n, 0) + x / len(poly.vertices)
    zc = sum(verts[i].z for i in poly.vertices) / len(poly.vertices)
    hand = share(w, ("Hand", "Finger")) > 0.6  # the cuffs move with the hands, but end at the wrist
    if hand and abs(sum(verts[i].x for i in poly.vertices) / len(poly.vertices)) > 0.597:
        paint = skin
    else:
        paint = mask
    if not hand and share(w, ("Spine", "Arm", "arm", "Clavicle")) < 0.4 and zc < 0.93:
        continue
    if share(w, ("Thigh", "Calf", "Foot", "Toe")) > 0.5:
        continue
    q = np.array([uvs[li].uv[:] for li in poly.loop_indices]) % 1.0 * 1024
    lo, hi = np.floor(q.min(0)).astype(int) - 1, np.ceil(q.max(0)).astype(int) + 1
    xs, ys = np.meshgrid(np.arange(max(lo[0], 0), min(hi[0], 1024)), np.arange(max(lo[1], 0), min(hi[1], 1024)))
    for k in range(1, len(q) - 1):
        a, b, c3 = q[0], q[k], q[k + 1]
        d = (b[1] - c3[1]) * (a[0] - c3[0]) + (c3[0] - b[0]) * (a[1] - c3[1])
        if abs(d) < 1e-9:
            continue
        u = ((b[1] - c3[1]) * (xs + .5 - c3[0]) + (c3[0] - b[0]) * (ys + .5 - c3[1])) / d
        v = ((c3[1] - a[1]) * (xs + .5 - c3[0]) + (a[0] - c3[0]) * (ys + .5 - c3[1])) / d
        hit = (u > -.06) & (v > -.06) & (u + v < 1.06)
        paint[ys[hit], xs[hit]] = True
for _ in range(5):  # and neither may the texture right beside them
    skin[1:] |= skin[:-1]
    skin[:-1] |= skin[1:]
    skin[:, 1:] |= skin[:, :-1]
    skin[:, :-1] |= skin[:, 1:]
rgb = bodypx[..., :3]
lum = rgb.mean(-1)
cloth_px = mask & ~skin & (lum > 0.30) & (rgb[..., 0] - rgb[..., 2] < 0.27)  # skin is more saturated than the beige wool
red = np.stack([lum * 0.86, lum * 0.13, lum * 0.10], -1)
rgb[cloth_px] = red[cloth_px]
_, headpx = image(T % "head_color", 1024)
_, hairpx = image(T % "opacity_color", 512)
grey = hairpx[..., :3].mean(-1, keepdims=True)
hairpx[..., :3] = np.clip(grey * np.array([1.9, 1.85, 1.8]) + 0.05, 0, 1)  # greying, as a father-in-law
_, bn = image(T % "body_normal", 1024)
_, hn = image(T % "head_normal", 512)
mats = {
    "body": material("dave_body", tex=saved("shirt_colour", bodypx), normal=saved("shirt_bumps", bn, False), rough=0.86),
    "head": material("dave_head", tex=saved("face_colour", headpx), normal=saved("face_bumps", hn, False), rough=0.6),
    "opacity": material("dave_hair", tex=saved("hair_colour", hairpx, True, True), rough=0.95, clip_alpha=True, spec=0.05),
}
for i, n in enumerate(matname):
    body.data.materials[i] = mats[n.split("_")[-1]]
apron_mat = material("dave_apron", (0.40, 0.385, 0.35), rough=0.92, spec=0.15)
cap_mat = material("dave_cap", (0.014, 0.026, 0.065), rough=0.85, spec=0.2)

# ---------- apron: hangs from the chest, over the belly, to mid thigh ----------
parts = []
ROWS, COLS = 26, 17
grid = []
for r in range(ROWS):
    z = 1.385 - r * (1.385 - 0.60) / (ROWS - 1)
    half = 0.115 if z > 1.24 else 0.115 + min(1.0, (1.24 - z) / 0.12) * 0.095
    row = []
    for c_ in range(COLS):
        x = (c_ / (COLS - 1) * 2 - 1) * half
        hit = torso.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)))[0]
        row.append(Vector((x, hit.y if hit else None, z)) if hit else Vector((x, 0.0, z)))
    grid.append(row)
Y = np.array([[p.y for p in r] for r in grid])
for r in range(ROWS):  # cloth bridges hollows (between the legs, under the belly) instead of filling them
    for _ in range(12):
        Y[r, 1:-1] = np.minimum(Y[r, 1:-1], (Y[r, :-2] + Y[r, 2:]) / 2)
for c_ in range(COLS):
    for r in range(1, ROWS):
        Y[r, c_] = min(Y[r, c_], Y[r - 1, c_] + 0.012)
for _ in range(2):
    Y[1:-1, 1:-1] = np.minimum(Y[1:-1, 1:-1], (Y[1:-1, 1:-1] * 2 + Y[:-2, 1:-1] + Y[2:, 1:-1]) / 4)
for r in range(ROWS):
    for c_ in range(COLS):
        grid[r][c_].y = Y[r, c_] - 0.016 - 0.022 * max(0, min(1, (1.06 - grid[r][c_].z) / 0.12))


def apron_weights(p):
    if p.z > 0.95:
        return body_weights(p)
    down = min(1.0, (0.95 - p.z) / 0.10)
    left = max(0.0, min(1.0, 0.5 + p.x / 0.13))
    out = {n: x * (1 - down) for n, x in body_weights(p).items()}
    for n, x in (("Bip01 L Thigh", left), ("Bip01 R Thigh", 1 - left)):
        out[n] = out.get(n, 0) + x * down
    return out


parts.append(cloth("Apron", grid, apron_weights, apron_mat))


def ribbon(name, path, width, axis_z=True):
    """A flat strap laid on the body along a path of world points."""
    rows = [[], []]
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        loc, nor, _, _ = torso.find_nearest(p)
        side = Vector((0, 0, 1)) if axis_z else t.cross(nor).normalized()
        for s in (0, 1):
            q = loc + side * width * (s - 0.5)
            l2, n2, _, _ = torso.find_nearest(q)
            rows[s].append(l2 + n2 * 0.011)
    return cloth(name, rows, body_weights, apron_mat, 0.004)


waist = []
for i in range(33):  # from one apron edge, around the back, to the other
    a = math.radians(62) + math.radians(236) * i / 32
    d = Vector((math.sin(a), -math.cos(a), 0))
    hit = torso.ray_cast(Vector((0, -0.02, 1.02)) + d * 0.8, -d)[0]
    waist.append(hit)
parts.append(ribbon("ApronTie", waist, 0.03))
for s in (-1, 1):
    a, b, e = Vector((s * 0.105, -0.14, 1.375)), Vector((s * 0.085, 0.0, 1.52)), Vector((0, 0.09, 1.50))
    path = [a.lerp(b, i / 8) for i in range(9)] + [b.lerp(e, i / 6) for i in range(1, 7)]
    parts.append(ribbon("ApronStrap", path, 0.024, False))

# ---------- cap ----------
hv = [verts[i] for f in head_faces for i in f]
ztop = max(p.z for p in hv)
cy = (min(p.y for p in hv) + max(p.y for p in hv)) / 2
centre = Vector((0, cy + 0.005, ztop - 0.088))
RINGS, SEG = 10, 33
rad = np.zeros((RINGS, SEG))
for r in range(RINGS):
    el = math.pi / 2 * (1 - r / (RINGS - 1)) - 0.02
    for s in range(SEG):
        a = math.pi * 2 * s / (SEG - 1)
        d = Vector((math.cos(el) * math.sin(a), -math.cos(el) * math.cos(a), math.sin(el)))
        hit = head.ray_cast(centre + d * 0.6, -d)[0]
        rad[r, s] = (hit - centre).length if hit else 0.1
rad[0] = rad[0].mean()
for _ in range(14):  # a stiff cap is smooth: average out the hair under it
    rad[1:-1] = (rad[1:-1] * 2 + rad[:-2] + rad[2:]) / 4
    ring = rad[:, :-1]
    rad[:, :-1] = (ring * 2 + np.roll(ring, 1, 1) + np.roll(ring, -1, 1)) / 4
    rad[:, -1] = rad[:, 0]
grid = []
for r in range(RINGS):
    el = math.pi / 2 * (1 - r / (RINGS - 1)) - 0.02
    row = []
    for s in range(SEG):
        a = math.pi * 2 * s / (SEG - 1)
        d = Vector((math.cos(el) * math.sin(a), -math.cos(el) * math.cos(a), math.sin(el)))
        row.append(centre + d * (rad[r, s] + 0.006))
    grid.append(row)
HEAD = {"Bip01 Head": 1.0}
for i in {i for f in head_faces for i in f}:  # press the hair flat where the cap covers it
    d = verts[i] - centre
    if d.z > 0.004 and d.length > 0.01:
        el, a = math.asin(max(-1, min(1, d.z / d.length))), math.atan2(d.x, -d.y) % (math.pi * 2)
        limit = rad[min(RINGS - 1, int(round((math.pi / 2 - 0.02 - el) / (math.pi / 2) * (RINGS - 1)))), int(round(a / (math.pi * 2) * (SEG - 1)))] - 0.006
        if d.length > limit:
            body.data.vertices[i].co = WI @ (centre + d * (limit / d.length))
parts.append(cloth("Cap", grid, lambda p: HEAD, cap_mat, 0.004))
brim = []
for k in range(6):
    t = k / 5
    row = []
    for s in range(15):
        a = (s / 14 * 2 - 1) * 1.05
        base = centre + Vector((math.sin(a), -math.cos(a), 0)) * (rad[-1, int(round(a / (2 * math.pi) * (SEG - 1))) % (SEG - 1)] + 0.006)
        reach = 0.066 * t * math.cos(a * 0.85)
        row.append(base + Vector((math.sin(a) * 0.25, -1, 0)).normalized() * reach + Vector((0, 0, -0.004 * t - 0.022 * (a / 1.05) ** 2 * t)))
    brim.append(row)
parts.append(cloth("Brim", brim, lambda p: HEAD, cap_mat, 0.004))

# ---------- sunglasses and mustache, laid on the face ----------
def on_face(x, z):
    return head.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)))[0]


eyes = [v for v, w in zip(verts, vweights) if share(w, ("Eye",)) > 0.5 and "Lid" not in "".join(w)]
eye_z = sum(p.z for p in eyes) / len(eyes)
nose = max((on_face(0, z) for z in np.linspace(eye_z - 0.055, eye_z - 0.02, 15)), key=lambda p: -p.y)
print("eye height %.3f, nose tip %.3f %.3f" % (eye_z, nose.y, nose.z))
glass_mat = material("dave_glasses", (0.012, 0.012, 0.014), rough=0.12, spec=0.6)
bristle_mat = material("dave_mustache", (0.13, 0.115, 0.10), rough=0.95, spec=0.05)
HX = max(abs(p.x) for p in hv if abs(p.z - eye_z) < 0.02 and abs(p.y - cy) < 0.05)
lens = []
for r in range(9):
    t = r / 8 * 2 - 1
    row = []
    for c_ in range(25):
        x = (c_ / 24 * 2 - 1) * 0.064
        gap = max(0.0, 1 - abs(x) / 0.012)  # the bridge is only a thin bar over the nose
        lower = -0.023 * (1 - 0.45 * (abs(x) / 0.064) ** 4)
        z = eye_z + 0.002 + (0.014 if t > 0 else -lower) * t
        if gap > 0 and t < 0.4:
            z = z + ((eye_z + 0.008) - z) * min(1, gap * 1.6)
        row.append(Vector((x, nose.y + 0.012 + 5.0 * x * x, z)))
    lens.append(row)
parts.append(cloth("Lenses", lens, lambda p: HEAD, glass_mat, 0.003))
for s in (-1, 1):
    a, b = Vector((s * 0.063, nose.y + 0.032, eye_z + 0.010)), Vector((s * (HX + 0.004), cy + 0.01, eye_z + 0.004))
    parts.append(cloth("Temple", [[a.lerp(b, i / 6) + Vector((s * 0.006 * math.sin(i / 6 * math.pi), 0, h)) for i in range(7)] for h in (-0.003, 0.003)], lambda p: HEAD, glass_mat, 0.003))
tache = []
for r in range(9):
    row = []
    for c_ in range(25):
        u = c_ / 24 * 2 - 1
        top = nose.z - 0.011 - 0.017 * abs(u) ** 1.6  # full in the middle, drooping past the mouth
        x, z = u * 0.041, top - r / 8 * (0.021 * (1 - 0.45 * u * u))
        puff = 0.006 + 0.007 * math.sin((r + 0.5) / 9 * math.pi) * (1 - 0.7 * u * u)
        row.append(on_face(x, z) + Vector((0, -puff, 0)))
    tache.append(row)
for _ in range(2):  # bridge the dent under the nose
    for r in range(9):
        for c_ in range(1, 24):
            tache[r][c_].y = min(tache[r][c_].y, (tache[r][c_ - 1].y + tache[r][c_ + 1].y) / 2)
parts.append(cloth("Mustache", tache, lambda p: HEAD, bristle_mat, 0.006))

# ---------- join, animate, export ----------
bpy.ops.object.select_all(action="DESELECT")
for o in parts:
    o.select_set(True)
body.select_set(True)
bpy.context.view_layer.objects.active = body
uvname = body.data.uv_layers.active.name
for o in parts:
    o.data.uv_layers[0].name = uvname
bpy.ops.object.join()
body.name = "BigDaveBody"
while body.data.color_attributes:  # left over from the scan, never drawn
    body.data.color_attributes.remove(body.data.color_attributes[0])

AW = arm.matrix_world.copy()
arm.animation_data_clear()
arm.matrix_world = AW
for a in list(bpy.data.actions):
    bpy.data.actions.remove(a)
sc = bpy.context.scene
sc.render.fps = 30
LOCAL = {b.name: b.parent.matrix_local.inverted() @ b.matrix_local if b.parent else b.matrix_local.copy() for b in arm.data.bones}
AWI, S = AW.inverted(), Matrix.Scale(AW.to_scale().x, 4)
for name, seq in (("walk", walk), ("idle", idle)):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    arm.animation_data_create().action = act
    prev = {}
    for f, p in enumerate(seq):
        P = positions(p)
        M = {n: AWI @ Matrix.Translation(P[n]) @ p[1][n].to_matrix().to_4x4() @ S for n in NAMES}
        for n in NAMES:
            basis = LOCAL[n].inverted() @ (M[PARENT[n]].inverted() @ M[n] if PARENT[n] else M[n])
            pb = arm.pose.bones[n]
            pb.rotation_mode = "QUATERNION"
            loc, q, _ = basis.decompose()
            if n in prev and prev[n].dot(q) < 0:
                q.negate()
            prev[n] = q.copy()
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f)
            if n == ROOT:
                pb.location = loc
                pb.keyframe_insert("location", frame=f)
arm["stride"] = stride
# Keep the PNGs: Godot 4.8 cannot read the colour JPEGs that Blender 5.3 writes.
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_tangents=False, export_animation_mode="ACTIONS",
                          export_image_format="AUTO", export_optimize_animation_size=True)
print("wrote", OUT, os.path.getsize(OUT))
