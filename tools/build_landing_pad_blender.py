"""Build Studio Blender 5.3.1 hero homestead_landing_pad.glb (0.92m radius illuminated drone charging H-pad)."""
import math
import os
import bpy

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/homestead_landing_pad.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, base_color, roughness=0.5, metallic=0.0, emission=None, emission_strength=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (*base_color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def add_bar(name, loc, scale, mat):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.008
    bev.segments = 2
    bpy.ops.object.modifier_apply(modifier=bev.name)
    obj.data.materials.append(mat)
    return obj


def main():
    clear_scene()
    steel_mat = make_pbr_mat("BrushedDeckSteel", (0.12, 0.14, 0.18), roughness=0.34, metallic=0.78)
    rubber_mat = make_pbr_mat("PerimeterRubber", (0.07, 0.08, 0.09), roughness=0.82, metallic=0.05)
    hazard_mat = make_pbr_mat("HazardAmber", (0.88, 0.62, 0.12), roughness=0.45, metallic=0.10)
    glow_mat = make_pbr_mat("ChargingRingGlow", (0.20, 1.0, 0.65), roughness=0.2, metallic=0.0, emission=(0.20, 1.0, 0.65), emission_strength=2.8)
    emblem_mat = make_pbr_mat("HEmblemGlow", (0.85, 0.96, 0.92), roughness=0.25, metallic=0.1, emission=(0.45, 0.95, 0.78), emission_strength=1.2)

    # 1. Beveled octagonal-circular steel charging base plate (centered at z=0, height=0.06)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=0.90, depth=0.06, location=(0.0, 0.0, 0.0))
    deck = bpy.context.active_object
    deck.name = "PadDeckPlate"
    bev = deck.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.015
    bev.segments = 2
    bpy.ops.object.modifier_apply(modifier=bev.name)
    deck.data.materials.append(steel_mat)

    # 2. Rubberized outer bumper ring
    bpy.ops.mesh.primitive_torus_add(major_radius=0.91, minor_radius=0.028, major_segments=32, minor_segments=10, location=(0.0, 0.0, -0.005))
    bumper = bpy.context.active_object
    bumper.name = "RubberBumper"
    bumper.data.materials.append(rubber_mat)

    # 3. Illuminated emerald charging ring
    bpy.ops.mesh.primitive_torus_add(major_radius=0.72, minor_radius=0.036, major_segments=36, minor_segments=12, location=(0.0, 0.0, 0.036))
    ring = bpy.context.active_object
    ring.name = "ChargingGlowRing"
    ring.data.materials.append(glow_mat)

    # 4. Raised H-pad landing emblem in center
    add_bar("H_Left", (-0.20, 0.0, 0.036), (0.09, 0.56, 0.014), emblem_mat)
    add_bar("H_Right", (0.20, 0.0, 0.036), (0.09, 0.56, 0.014), emblem_mat)
    add_bar("H_Cross", (0.0, 0.0, 0.036), (0.38, 0.09, 0.014), emblem_mat)

    # 5. Four perimeter tie-down & beacon bollards at 45-degree corners
    for i in range(4):
        ang = math.radians(45.0 + i * 90.0)
        bx, by = math.cos(ang) * 0.82, math.sin(ang) * 0.82
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=0.045, depth=0.09, location=(bx, by, 0.045))
        post = bpy.context.active_object
        post.name = f"BeaconPost_{i}"
        post.data.materials.append(hazard_mat)

        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.032, location=(bx, by, 0.095))
        lens = bpy.context.active_object
        lens.name = f"BeaconLens_{i}"
        lens.data.materials.append(glow_mat)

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
