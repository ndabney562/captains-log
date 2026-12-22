extends SceneTree
## Faults seen in the live yard on 2026-12-22: far grass broke up into black dots, because its textures had no
## smaller versions for distance, and metre-tall needles stood on the drone, because a SphereMesh is 1 m tall
## until its height is set. Close grass was speckled too: its bumps were too strong for a sun this low. Smoke was
## made of hard see-through balls.

var _passed := 0
var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if ok: _passed += 1
	else: _failed += 1

func _initialize() -> void:
	await process_frame
	for set_name in ["forest_ground", "dirt_trail", "wet_mud", "wood_planks", "corrugated_metal"]:
		for map_name in ["albedo", "normal", "roughness"]:
			var tex := load("res://assets/textures/%s/%s.jpg" % [set_name, map_name]) as Texture2D
			var img := tex.get_image() if tex != null else null
			check(img != null and img.has_mipmaps() and img.is_compressed(), "%s %s has smaller versions and is compressed" % [set_name, map_name])
	var drone: Node = load("res://scenes/drone.tscn").instantiate()
	root.add_child(drone)
	await process_frame
	var spheres := 0
	var stretched := PackedStringArray()
	for n in drone.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = n.mesh if n is MeshInstance3D else (n.draw_pass_1 if n is GPUParticles3D else null)
		if mesh is SphereMesh:
			spheres += 1
			if not is_equal_approx(mesh.height, mesh.radius * 2.0):
				stretched.append("%s %.3f wide, %.3f tall" % [n.name, mesh.radius * 2.0, mesh.height])
	check(spheres >= 5, "the drone's lights and antenna cap were found (%d)" % spheres)
	check(stretched.is_empty(), "every ball on the drone is round: %s" % ", ".join(stretched))

	var depth := RegEx.create_from_string("NORMAL_MAP_DEPTH = mix\\(([0-9.]+)").search(FileAccess.get_file_as_string("res://shaders/homestead_terrain.gdshader"))
	check(depth != null and depth.get_string(1).to_float() <= 0.5, "the ground's bumps are soft enough for a low sun")
	var picture_bytes := 0
	for dir in ["forest_ground", "dirt_trail", "wet_mud", "wood_planks", "corrugated_metal"]:
		for map_name in ["albedo", "normal", "roughness"]:
			picture_bytes += (load("res://assets/textures/%s/%s.jpg" % [dir, map_name]) as Texture2D).get_image().get_data_size()
	check(picture_bytes < 40_000_000, "the ground, wood and metal pictures stay under 40 MB (%.0f MB)" % (picture_bytes / 1e6))

	var yard: Node = load("res://scenes/homestead_main.tscn").instantiate()
	root.add_child(yard)
	await process_frame
	await process_frame
	for puff_name in ["ChimneySmoke", "BBQSmoke", "PropWashDust"]:
		var puffs := yard.find_child(puff_name, true, false) as GPUParticles3D
		var mat: StandardMaterial3D = puffs.draw_pass_1.surface_get_material(0) if puffs != null else null
		check(mat != null and mat.albedo_texture != null and mat.billboard_mode == BaseMaterial3D.BILLBOARD_PARTICLES,
			"%s is soft puffs that face the camera" % puff_name)
		check(puffs != null and puffs.process_material.color_ramp != null, "%s fades out" % puff_name)
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
