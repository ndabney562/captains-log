extends SceneTree
## Guards the WebGL2 budget: light models, merged props, and no per-frame audio synthesis.

var _passed := 0
var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if ok: _passed += 1
	else: _failed += 1

func tris(path: String) -> int:
	var total := 0
	var scene := (load(path) as PackedScene).instantiate()
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		total += m.mesh.get_faces().size() / 3
	scene.free()
	return total

func size_of(path: String) -> Vector3:
	var box := AABB()
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var n: Node = m
		while n != scene:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var part := xf * m.mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	scene.free()
	return box.size

func _init() -> void:
	const ENV := "res://assets/models/env/%s/%s_1k.gltf"
	var budget := {"fir_sapling": 90000, "pine_sapling_small": 90000, "fir_sapling_far": 26000, "pine_sapling_small_far": 26000,
		"shrub_01": 9000, "shrub_02": 12000, "dead_tree_trunk": 6000, "tree_stump_01": 4000, "rock_moss_set_01": 10000,
		"grass_medium_01": 8000, "fern_02": 7000, "Lantern_01": 7000}
	for model: String in budget:
		var n := tris(ENV % [model.trim_suffix("_far"), model])
		check(n > 0 and n <= budget[model], "%s: %d triangles (budget %d)" % [model, n, budget[model]])

	# The builder has always placed each file whole, every plant in it included. These are the sizes
	# of the original, unthinned files, so thinning may not add, drop or move a plant.
	var original_size := {"fir_sapling": Vector3(2.74, 1.30, 0.83), "pine_sapling_small": Vector3(2.64, 1.30, 0.77),
		"fir_sapling_far": Vector3(2.74, 1.30, 0.83), "pine_sapling_small_far": Vector3(2.64, 1.30, 0.77),
		"shrub_01": Vector3(2.59, 0.40, 0.22), "shrub_02": Vector3(6.05, 1.70, 2.29), "dead_tree_trunk": Vector3(3.05, 0.29, 0.28),
		"tree_stump_01": Vector3(1.43, 0.57, 1.59), "rock_moss_set_01": Vector3(8.00, 1.77, 6.95),
		"grass_medium_01": Vector3(5.60, 0.34, 0.33), "fern_02": Vector3(1.97, 0.43, 1.72), "Lantern_01": Vector3(0.12, 0.29, 0.10)}
	for model: String in original_size:
		var size := size_of(ENV % [model.trim_suffix("_far"), model])
		check((size - original_size[model]).abs().length() < 0.04, "%s keeps its original footprint %s" % [model, size])

	var lantern := (load(ENV % ["Lantern_01", "Lantern_01"]) as PackedScene).instantiate()
	var lantern_surfaces := 0
	for m: MeshInstance3D in lantern.find_children("*", "MeshInstance3D", true, false):
		lantern_surfaces += m.mesh.get_surface_count()
	check(lantern_surfaces == 2, "lantern keeps its brass and its glass")
	lantern.free()

	# _spawn_conifer and CONIFER_NEAR_M have been in homestead_world_builder.gd (a Node3D) since PR #2:
	# it loads <model>_1k.gltf up close and <model>_far_1k.gltf past CONIFER_NEAR_M.
	var builder := HomesteadWorldBuilder.new()
	for model: String in ["fir_sapling", "pine_sapling_small"]:
		var spot := Node3D.new()
		builder._spawn_conifer(ENV % [model, model], spot, Vector3.ZERO, 0.0, 1.0, false)
		var near_tris := 0
		var far_tris := 0
		for g: MeshInstance3D in spot.find_children("*", "MeshInstance3D", true, false):
			var n := g.mesh.get_faces().size() / 3
			if g.visibility_range_end == HomesteadWorldBuilder.CONIFER_NEAR_M: near_tris += n
			if g.visibility_range_begin == HomesteadWorldBuilder.CONIFER_NEAR_M: far_tris += n
		check(near_tris == tris(ENV % [model, model]) and far_tris == tris(ENV % [model, model + "_far"]), "%s swaps to its far model" % model)
		spot.free()
	builder.free()

	var src := "res://assets/models/homestead_chimney.glb"
	var merged := MeshMerger.instantiate(src)
	var mesh := (merged.get_child(0) as MeshInstance3D).mesh
	check(merged.get_child_count() == 1 and mesh.get_surface_count() <= 8, "chimney merges to %d surfaces" % mesh.get_surface_count())
	check(mesh.get_faces().size() / 3 == tris(src), "merging keeps every triangle")
	var again := MeshMerger.instantiate(src)
	check((again.get_child(0) as MeshInstance3D).mesh == mesh, "repeated props share one mesh")
	merged.free()
	again.free()

	var hum := DroneAudioSynth.make_loop(DroneAudioSynth.motor_samples())
	check(hum.loop_mode == AudioStreamWAV.LOOP_FORWARD and hum.data.size() == hum.loop_end * 2, "motor hum is a looping sample")
	check(OuthouseSpatialAudio.knock_samples().size() > 1000, "door knock is rendered up front")
	var synth := DroneAudioSynth.new()
	synth._ready()
	check(synth.stream is AudioStreamWAV and (synth.get_node("PropWash") as AudioStreamPlayer).stream is AudioStreamWAV, "drone plays samples, not a generator")
	synth.free()
	var knock := OuthouseSpatialAudio.new()
	knock._ready()
	check(knock.stream is AudioStreamWAV, "door knock plays a sample, not a generator")
	knock.free()

	# Merging must refuse scenes that would lose something
	for extra: Node in [Marker3D.new(), StaticBody3D.new(), OmniLight3D.new(), AnimationPlayer.new(), null]:
		var scene := Node3D.new()
		var part := MeshInstance3D.new()
		part.mesh = BoxMesh.new()
		scene.add_child(part)
		if extra != null:
			scene.add_child(extra)
		check((MeshMerger.merge_tree(scene) == null) == (extra != null), "merge %s" % ("keeps a scene with %s" % extra.get_class() if extra != null else "accepts plain meshes"))
		part.visible = false
		check(MeshMerger.merge_tree(scene) == null, "a hidden part is never merged in")
		scene.free()

	print("Web performance: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
