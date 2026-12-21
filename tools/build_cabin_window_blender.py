"""Build Studio Blender 5.3.1 hero homestead_cabin_window.glb (2.05x1.75x0.16m 4-pane timber sash window with warm lantern glass)."""
import os
import bpy

OUT_GLB = "/Users/noahdabney/AI.Stuff/Apps/Outhouse.Airlift/assets/models/homestead_cabin_window.glb"


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_mat(name, base_color, roughness=0.82, metallic=0.0, emission=None, emission_strength=0.0):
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


def add_beam(name, loc, scale, mat):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bev = obj.modifiers.new(name="Bevel", type="BEVEL")
    bev.width = 0.012
    bev.segments = 2
    bpy.ops.object.modifier_apply(modifier=bev.name)
    obj.data.materials.append(mat)
    return obj


def main():
    clear_scene()
    wood_mat = make_pbr_mat("DarkCedarTrim", (0.20, 0.14, 0.09), roughness=0.88)
    sill_mat = make_pbr_mat("WeatheredSill", (0.27, 0.19, 0.13), roughness=0.85)
    iron_mat = make_pbr_mat("WindowIron", (0.14, 0.14, 0.15), roughness=0.60, metallic=0.84)
    glass_mat = make_pbr_mat(
        "WarmCabinGlass",
        (1.0, 0.84, 0.52),
        roughness=0.18,
        metallic=0.05,
        emission=(1.0, 0.64, 0.24),
        emission_strength=2.2,
    )

    # Outer frame rails (Blender X = width 2.05, Blender Z = height 1.75, Blender Y = depth 0.18)
    add_beam("FrameTop", (0.0, 0.0, 0.82), (2.10, 0.18, 0.13), wood_mat)
    add_beam("FrameBottom", (0.0, 0.0, -0.82), (2.10, 0.18, 0.13), wood_mat)
    add_beam("FrameLeft", (-0.96, 0.0, 0.0), (0.13, 0.18, 1.56), wood_mat)
    add_beam("FrameRight", (0.96, 0.0, 0.0), (0.13, 0.18, 1.56), wood_mat)

    # Protruding windowsill & decorative top header lintel
    add_beam("WindowSill", (0.0, -0.06, -0.90), (2.26, 0.28, 0.09), sill_mat)
    add_beam("HeaderLintel", (0.0, -0.04, 0.91), (2.22, 0.24, 0.10), sill_mat)

    # Warm glowing recessed glass pane
    add_beam("WarmGlassPane", (0.0, 0.01, 0.0), (1.82, 0.06, 1.52), glass_mat)

    # Sash cross mullions (proud of glass)
    add_beam("MullionVertical", (0.0, -0.03, 0.0), (0.075, 0.12, 1.56), wood_mat)
    add_beam("MullionHorizontal", (0.0, -0.03, 0.0), (1.86, 0.12, 0.075), wood_mat)

    # Four wrought-iron corner brackets
    for sx in (-0.95, 0.95):
        for sz in (-0.80, 0.80):
            add_beam(f"Bracket_{sx}_{sz}", (sx, -0.095, sz), (0.14, 0.025, 0.14), iron_mat)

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
