"""Build Studio Blender 5.3.1 hero bbq_string_light_post.glb (3.5m weathered cedar post with wrought-iron collar and shepherd hook)."""
import math
import os
import sys
from pathlib import Path
import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pbr_png_helper as tex

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/bbq_string_light_post.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main():
    clear_scene()
    wood_mat = tex.make_wood_mat("WeatheredCedarPost", (0.28, 0.21, 0.15), roughness=0.90, seed=431)
    iron_mat = tex.make_metal_mat("WroughtIron", (0.14, 0.14, 0.15), roughness=0.62, metallic=0.85, rust=0.14, seed=439)
    brass_mat = tex.make_metal_mat("AgedBrass", (0.64, 0.48, 0.22), size=128, roughness=0.45, metallic=0.88, rust=0.05, seed=449)

    # 1. Square beveled cedar post (0.13m x 0.13m x 3.45m, resting on ground z=0)
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 1.725))
    post = bpy.context.active_object
    post.name = "CedarPost"
    post.scale = (0.13, 0.13, 3.45)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bev = post.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.015
    bev.segments = 2
    bpy.ops.object.modifier_apply(modifier=bev.name)
    post.data.materials.append(wood_mat)

    # 2. Chamfered pyramid wooden post cap
    bpy.ops.mesh.primitive_cone_add(vertices=4, radius1=0.115, radius2=0.02, depth=0.09, location=(0.0, 0.0, 3.495), rotation=(0.0, 0.0, math.radians(45.0)))
    cap = bpy.context.active_object
    cap.name = "PostCap"
    cap.data.materials.append(wood_mat)

    # 3. Concrete / iron ground anchor collar
    bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.115, depth=0.24, location=(0.0, 0.0, 0.12))
    base = bpy.context.active_object
    base.name = "IronAnchorCollar"
    base.data.materials.append(iron_mat)

    # 4. Upper iron strap band + brass bolts
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 3.28))
    band = bpy.context.active_object
    band.name = "UpperIronBand"
    band.scale = (0.148, 0.148, 0.07)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    band.data.materials.append(iron_mat)

    for sx in (-0.078, 0.078):
        bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.014, depth=0.022, location=(sx, 0.0, 3.28), rotation=(0.0, math.radians(90.0), 0.0))
        bolt = bpy.context.active_object
        bolt.name = f"BrassBolt_{'L' if sx < 0 else 'R'}"
        bolt.data.materials.append(brass_mat)

    # 5. Curved wrought-iron shepherd hook bracket for string lights
    curve_data = bpy.data.curves.new("HookCurve", type="CURVE")
    curve_data.dimensions = "3D"
    curve_data.bevel_depth = 0.012
    curve_data.bevel_resolution = 4
    spline = curve_data.splines.new("POLY")
    pts = [
        (0.06, 0.0, 3.28),
        (0.16, 0.0, 3.32),
        (0.24, 0.0, 3.38),
        (0.28, 0.0, 3.35),
        (0.26, 0.0, 3.29),
    ]
    spline.points.add(len(pts) - 1)
    for i, (px, py, pz) in enumerate(pts):
        spline.points[i].co = (px, py, pz, 1.0)
    hook_obj = bpy.data.objects.new("ShepherdHook", curve_data)
    bpy.context.collection.objects.link(hook_obj)
    bpy.context.view_layer.objects.active = hook_obj
    hook_obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    hook_mesh = bpy.context.active_object
    hook_mesh.data.materials.append(iron_mat)

    # 6. Hanging ring at hook tip
    bpy.ops.mesh.primitive_torus_add(
        major_radius=0.032,
        minor_radius=0.008,
        major_segments=12,
        minor_segments=6,
        location=(0.26, 0.0, 3.27),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )
    ring = bpy.context.active_object
    ring.name = "HangingRing"
    ring.data.materials.append(brass_mat)

    for obj in bpy.data.objects:
        if obj.type == "MESH":
            for poly in obj.data.polygons:
                poly.use_smooth = True

    tex.apply_box_uvs_all(scale=0.9)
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
