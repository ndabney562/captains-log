"""Make the Poly Haven plants, rocks and logs light enough for the browser build.

Run:  blender -b --python tools/thin_env_models.py -- <src_env_dir> <out_env_dir> <model> [...]
Source files are the untouched Poly Haven 1k glTFs. The repo now holds the thinned ones, so take the
originals from git first:  git archive 5fcdb81 assets/models/env | tar -x -C <empty dir>
and pass <empty dir>/assets/models/env as <src_env_dir>. Conifers swap each
modelled needle for a two-triangle card and keep a share of them, widened to hold the silhouette.
Everything else uses Blender's collapse decimate. Textures and materials are not changed.
"""
import json
import os
import shutil
import sys

import bmesh
import bpy
import numpy as np

# model -> variants: file suffix, share of needles kept, needle length and width scale, stem collapse ratio.
# "" is what you see up close; "_far" stood in further away. The yard no longer uses the saplings:
# scripts/conifer_builder.gd grows full-size firs from the same scans (tools/bake_conifer_boughs.py).
NEEDLES = {"fir_sapling": [("", 0.7, 1.1, 1.3, 0.5), ("_far", 0.17, 1.5, 2.0, 0.2)],
           "pine_sapling_small": [("", 1.0, 1.0, 1.0, 0.3), ("_far", 0.3, 1.2, 1.7, 0.08)]}
# model -> collapse ratio
COLLAPSE = {"shrub_01": 0.05, "shrub_02": 0.4, "dead_tree_trunk": 0.05, "tree_stump_01": 0.08,
            "rock_moss_set_01": 0.14, "grass_medium_01": 0.3, "Lantern_01": 0.12, "fern_02": 1.0}
STEM_VERTS = 40  # connected pieces bigger than this are stems, not needles


def components(n, edges):
    lab = np.arange(n)
    while True:
        m = np.minimum(lab[edges[:, 0]], lab[edges[:, 1]])
        nxt = lab.copy()
        np.minimum.at(nxt, edges[:, 0], m)
        np.minimum.at(nxt, edges[:, 1], m)
        nxt = nxt[nxt]
        if (nxt == lab).all():
            return lab
        lab = nxt


def collapse(obj, ratio):
    mod = obj.modifiers.new("thin", "DECIMATE")
    mod.ratio = ratio
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)


def card_needles(obj, keep, length, width, stem_ratio, rng):
    me = obj.data
    n = len(me.vertices)
    co = np.empty(n * 3); me.vertices.foreach_get("co", co); co = co.reshape(-1, 3)
    no = np.empty(n * 3); me.vertex_normals.foreach_get("vector", no); no = no.reshape(-1, 3)
    ed = np.empty(len(me.edges) * 2, int); me.edges.foreach_get("vertices", ed); ed = ed.reshape(-1, 2)
    li = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", li)
    luv = np.empty(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", luv)
    uv = np.zeros((n, 2)); uv[li] = luv.reshape(-1, 2)
    vmat = np.zeros(n, int)
    for p in me.polygons:
        vmat[list(p.vertices)] = p.material_index
    twig = next(i for i, m in enumerate(me.materials) if "twig" in m.name)
    lab = components(n, ed)
    order = np.argsort(lab, kind="stable")
    groups = np.split(order, np.flatnonzero(np.diff(lab[order])) + 1)
    V, N, U, F = [], [], [], []
    drop = np.zeros(n, bool)
    for g in groups:
        if vmat[g[0]] != twig or len(g) > STEM_VERTS or len(g) < 4:
            continue
        drop[g] = True
        if rng.random() > keep:
            continue
        p = co[g]
        # the vertices nearest the four corners of the needle's patch of texture
        t = uv[g]; lo, hi = t.min(0), t.max(0)
        corners = [(lo[0], lo[1]), (hi[0], lo[1]), (hi[0], hi[1]), (lo[0], hi[1])]
        ids = list(dict.fromkeys(int(np.argmin(((t - c) ** 2).sum(1))) for c in corners))
        if len(ids) < 3:
            continue
        far = np.argmax(((p - p.mean(0)) ** 2).sum(1)); end = np.argmax(((p - p[far]) ** 2).sum(1))
        axis = p[end] - p[far]; axis /= np.linalg.norm(axis) + 1e-9
        root = p[np.argmin((p[:, 0] ** 2 + p[:, 1] ** 2))]  # end nearest the trunk stays put
        rel = p[ids] - root
        along = np.outer(rel @ axis, axis)
        q = root + along * length + (rel - along) * width
        k = len(V)
        V.extend(q); N.extend(no[g][ids]); U.extend(uv[g][ids]); F.append(list(range(k, k + len(ids))))
    # stems: drop the needles, then collapse what is left
    bm = bmesh.new(); bm.from_mesh(me); bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.flatnonzero(drop)], context="VERTS")
    bm.to_mesh(me); bm.free()
    collapse(obj, stem_ratio)
    # needle cards, joined back into the same object
    cards = bpy.data.meshes.new("cards")
    cards.from_pydata([tuple(v) for v in V], [], F)
    cards.materials.append(me.materials[twig])
    cards.polygons.foreach_set("use_smooth", [True] * len(F))
    layer = cards.uv_layers.new(name=me.uv_layers.active.name)
    li = np.empty(len(cards.loops), int); cards.loops.foreach_get("vertex_index", li)
    layer.data.foreach_set("uv", np.asarray(U)[li].ravel())
    cards.normals_split_custom_set_from_vertices([tuple(v) for v in N])
    cobj = bpy.data.objects.new("cards", cards)
    bpy.context.collection.objects.link(cobj)
    cobj.matrix_world = obj.matrix_world
    bpy.ops.object.select_all(action="DESELECT")
    cobj.select_set(True); obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()


def main():
    src, out, *models = sys.argv[sys.argv.index("--") + 1:]
    jobs = [(n, *v) for n in models for v in NEEDLES.get(n, [("",)])]
    for name, suffix, *shape in jobs:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        gltf = os.path.join(src, name, f"{name}_1k.gltf")
        bpy.ops.import_scene.gltf(filepath=gltf)
        rng = np.random.default_rng(7)
        for obj in [o for o in bpy.data.objects if o.type == "MESH"]:
            if name in NEEDLES:
                card_needles(obj, *shape, rng)
            elif not (name == "Lantern_01" and "glass" in obj.name):
                collapse(obj, COLLAPSE[name])
        # one object per model: far fewer draw calls, and Godot can build one set of LODs for it
        meshes = [o for o in bpy.data.objects if o.type == "MESH"]
        bpy.ops.object.select_all(action="DESELECT")
        for o in meshes:
            o.select_set(True)
        bpy.context.view_layer.objects.active = next(o for o in meshes if o.location.length < 1e-6) if any(
            o.location.length < 1e-6 for o in meshes) else meshes[0]
        if len(meshes) > 1:
            bpy.ops.object.join()
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        dst = os.path.join(out, name)
        os.makedirs(dst, exist_ok=True)
        tmp = os.path.join(dst, "_tmp")
        os.makedirs(tmp, exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(tmp, f"{name}_1k.gltf"), export_format="GLTF_SEPARATE",
                                  export_tangents=False, export_animations=False)
        # keep the original materials, textures and images exactly; only geometry changes
        old = json.load(open(gltf)); new = json.load(open(os.path.join(tmp, f"{name}_1k.gltf")))
        names = {m["name"]: i for i, m in enumerate(old["materials"])}
        missing = [m["name"] for m in new["materials"] if m["name"] not in names]
        assert not missing, f"{name}: materials not in the original file: {missing}"
        remap = {i: names[m["name"]] for i, m in enumerate(new["materials"])}
        for mesh in new["meshes"]:
            for prim in mesh["primitives"]:
                prim["material"] = remap[prim["material"]]
        views = set()
        for a in new["accessors"]:
            if "bufferView" in a:
                views.add(a["bufferView"])
        assert views == set(range(len(views))), "image data landed in the geometry buffer"
        for key in ("materials", "textures", "images", "samplers", "extensionsUsed"):
            new.pop(key, None)
            if key in old:
                new[key] = old[key]
        exported_bin = new["buffers"][0]["uri"]
        new["buffers"][0]["uri"] = f"{name}{suffix}.bin"
        json.dump(new, open(os.path.join(dst, f"{name}{suffix}_1k.gltf"), "w"), indent=1)
        shutil.copy(os.path.join(tmp, exported_bin), os.path.join(dst, new["buffers"][0]["uri"]))
        shutil.rmtree(tmp)
        tris = sum(new["accessors"][p["indices"]]["count"] // 3 for m in new["meshes"] for p in m["primitives"])
        print(f"THIN {name}{suffix}: {tris} triangles")


main()
