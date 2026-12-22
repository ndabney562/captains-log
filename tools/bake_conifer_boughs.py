"""Bake eight fir boughs into one card atlas for scripts/conifer_builder.gd.

Run:  blender -b --python tools/bake_conifer_boughs.py -- <src_env_dir> <out_dir>
Each bough is built from the Poly Haven fir saplings (CC0) at their real size, so its needles are real size too.
Source files are the untouched scans; take them from git first:
  git archive 5fcdb81 assets/models/env/fir_sapling | tar -x -C <empty dir>
and pass <empty dir>/assets/models/env as <src_env_dir>.
Writes bough_albedo.png (color, shaded where needles are packed, with alpha) and bough_normal.png. Cells are
2 across and 4 down; in each the bough starts at the middle of the left edge and grows to the right.
"""
import math
import os
import random
import sys

import bpy
import numpy as np

SRC, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
COLS, ROWS, CELL_W, CELL_H = 2, 4, 1024, 512
LENGTH = 2.8  # metres of bough across one cell
SAMPLES = 24

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, "fir_sapling", "fir_sapling_1k.gltf"))
saplings = sorted((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: o.name)
scene = bpy.context.scene
for o in saplings:
    scene.collection.objects.unlink(o) if o.name in scene.collection.objects else None
    o.hide_render = True


def node(tree, kind):
    return next(n for n in tree.nodes if n.type == kind)


def rewire(mode):
    """Make every material glow with its plain color (times soft shading) or with its normal."""
    for m in {s.material for o in saplings for s in o.material_slots}:
        t = m.node_tree
        out = node(t, "OUTPUT_MATERIAL")
        em = t.nodes.get("bake_em") or t.nodes.new("ShaderNodeEmission")
        em.name = "bake_em"
        if mode == "color":
            tex = next(n for n in t.nodes if n.type == "TEX_IMAGE" and "diff" in n.image.name)
            ao = t.nodes.new("ShaderNodeAmbientOcclusion")
            ao.inputs["Distance"].default_value = 0.10
            ao.samples = 8
            t.links.new(tex.outputs["Color"], ao.inputs["Color"])
            t.links.new(ao.outputs["Color"], em.inputs["Color"])
        else:
            geo = t.nodes.new("ShaderNodeNewGeometry")
            half = t.nodes.new("ShaderNodeVectorMath")
            half.operation = "MULTIPLY_ADD"
            half.inputs[1].default_value = half.inputs[2].default_value = (0.5, 0.5, 0.5)
            t.links.new(geo.outputs["Normal"], half.inputs[0])
            t.links.new(half.outputs[0], em.inputs["Color"])
        t.links.new(em.outputs[0], out.inputs["Surface"])


def place(which, x, y, z, yaw, scale, rng):
    """Lay one sapling on its side: its trunk becomes a twig that points along yaw."""
    o = bpy.data.objects.new("twig", saplings[which].data)
    scene.collection.objects.link(o)
    spin = rng.uniform(0, math.tau)
    from mathutils import Matrix
    o.matrix_world = (Matrix.Translation((x, y, z)) @ Matrix.Diagonal((1, 1, 0.45, 1)) @ Matrix.Rotation(yaw, 4, "Z")
                      @ Matrix.Rotation(math.pi / 2, 4, "Y") @ Matrix.Rotation(spin, 4, "Z") @ Matrix.Scale(scale, 4))
    return o


def bough(seed):
    rng = random.Random(seed)
    made = []
    curve = rng.uniform(-0.10, 0.10)
    axis = lambda x: curve * math.sin(x / LENGTH * math.pi)
    # the leader: saplings end to end, each hiding the start of the next
    x = 0.0
    while x < LENGTH - 1.0:
        made.append(place(rng.randrange(3), x, axis(x), 0, rng.uniform(-0.06, 0.06), rng.uniform(0.85, 0.95), rng))
        x += 0.42
    made.append(place(0, LENGTH - 1.12, axis(LENGTH - 1.0), 0, 0, 0.80, rng))
    # side shoots, long near the trunk and short at the tip
    x, side = 0.22, rng.choice((-1, 1))
    while x < LENGTH - 0.7:
        room = 1.0 - x / LENGTH
        made.append(place(rng.randrange(3), x, axis(x), rng.uniform(-0.03, 0.03), side * rng.uniform(0.75, 1.0),
                          (0.42 + 0.42 * room) * rng.uniform(0.85, 1.1), rng))
        side = -side
        x += rng.uniform(0.10, 0.17)
    return made


cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
scene.collection.objects.link(cam)
scene.camera = cam
cam.data.type = "ORTHO"
cam.data.ortho_scale = LENGTH
cam.location = (LENGTH / 2, 0, 5)
r = scene.render
r.engine = "CYCLES"
scene.cycles.samples = SAMPLES
scene.cycles.use_denoising = False
scene.cycles.max_bounces = 0
r.film_transparent = True
r.resolution_x, r.resolution_y, r.resolution_percentage = CELL_W, CELL_H, 100
r.image_settings.file_format = "PNG"
r.image_settings.color_mode = "RGBA"
try:
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = "METAL"
    prefs.get_devices()
    for d in prefs.devices:
        d.use = True
    scene.cycles.device = "GPU"
except Exception as e:
    print("no GPU:", e)

os.makedirs(OUT, exist_ok=True)
sheets = {m: np.zeros((ROWS * CELL_H, COLS * CELL_W, 4), np.float32) for m in ("color", "normal")}
for mode in ("color", "normal"):
    rewire(mode)
    scene.view_settings.view_transform = "Standard" if mode == "color" else "Raw"
    for i in range(COLS * ROWS):
        made = bough(100 + i)
        r.filepath = os.path.join(OUT, "_cell.png")
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(r.filepath, check_existing=False)
        img.colorspace_settings.name = "Non-Color"  # keep the file's own numbers
        px = np.array(img.pixels[:], np.float32).reshape(CELL_H, CELL_W, 4)
        bpy.data.images.remove(img)
        col, row = i % COLS, i // COLS
        y0 = (ROWS - 1 - row) * CELL_H  # Blender counts rows from the bottom
        sheets[mode][y0:y0 + CELL_H, col * CELL_W:(col + 1) * CELL_W] = px
        for o in made:
            bpy.data.objects.remove(o)
        print("cell", mode, i, "covered %.2f" % (px[..., 3] > 0.5).mean())
os.remove(os.path.join(OUT, "_cell.png"))


def spread(rgb, a):
    """Fill the see-through parts with nearby color, so smaller mipmaps do not grow dark or bright edges."""
    out, w = rgb * a[..., None], a.copy()
    levels = [(out, w)]
    while min(out.shape[:2]) > 1:
        out = (out[0::2, 0::2] + out[1::2, 0::2] + out[0::2, 1::2] + out[1::2, 1::2]) / 4
        w = (w[0::2, 0::2] + w[1::2, 0::2] + w[0::2, 1::2] + w[1::2, 1::2]) / 4
        levels.append((out, w))
    fill = levels[-1][0] / np.maximum(levels[-1][1], 1e-6)[..., None]
    for out, w in reversed(levels[:-1]):
        fill = fill.repeat(2, 0).repeat(2, 1)
        fill = np.where(w[..., None] > 0.02, out / np.maximum(w, 1e-6)[..., None], fill)
    return fill


for mode, px in sheets.items():
    a = px[..., 3]
    rgb = spread(px[..., :3], a)
    out = np.dstack([rgb, a if mode == "color" else np.ones_like(a)]).astype(np.float32)
    img = bpy.data.images.new(mode, COLS * CELL_W, ROWS * CELL_H, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.alpha_mode = "CHANNEL_PACKED"
    img.pixels.foreach_set(np.clip(out, 0, 1).ravel())
    img.filepath_raw = os.path.join(OUT, "bough_albedo.png" if mode == "color" else "bough_normal.png")
    img.file_format = "PNG"
    img.save()
    print("wrote", img.filepath_raw)
