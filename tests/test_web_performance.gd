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

func _init() -> void:
	const ENV := "res://assets/models/env/%s/%s_1k.gltf"
	var budget := {"fir_sapling": 90000, "pine_sapling_small": 90000, "fir_sapling_far": 26000, "pine_sapling_small_far": 26000,
		"shrub_01": 9000, "shrub_02": 12000, "dead_tree_trunk": 6000, "tree_stump_01": 4000, "rock_moss_set_01": 10000,
		"grass_medium_01": 8000, "fern_02": 7000}
	for model: String in budget:
		var n := tris(ENV % [model.trim_suffix("_far"), model])
		check(n > 0 and n <= budget[model], "%s: %d triangles (budget %d)" % [model, n, budget[model]])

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
