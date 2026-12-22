extends SceneTree
## Big Dave has to move like a person: planted feet stay planted, arms swing, knees bend, he faces where he
## walks, and he goes around the grill, the table, the light post and the laundry instead of through them.

const PATH := "res://scripts/big_dave.gd"
const STEP := 1.0 / 60.0

var _passed := 0
var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if ok: _passed += 1
	else: _failed += 1

func _initialize() -> void:
	await process_frame  # nodes only have a place in the world once the tree is running
	if ResourceLoader.exists(PATH):
		_run()
		await _yard()
	else:
		check(false, "scripts/big_dave.gd exists")
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)

func bone(skeleton: Skeleton3D, name_part: String) -> Vector3:
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(name_part)).origin

func _run() -> void:
	var ground := func(x: float, z: float) -> float: return 0.1 * sin(x) + 0.05 * z
	var dave: Node3D = load(PATH).new()
	root.add_child(dave)
	dave.setup(ground)
	dave.set_process(false)
	var found := dave.find_children("*", "Skeleton3D", true, false)
	check(found.size() == 1, "the model has a skeleton")
	if found.is_empty():
		return
	var sk: Skeleton3D = found[0]
	check(sk.find_bone("Bip01 L Foot") >= 0 and sk.find_bone("Bip01 R Hand") >= 0, "the skeleton has feet and hands")

	var seconds: float = dave.loop_seconds() + 1.0
	var slip := 0.0
	var worst_facing := 1.0
	var clearance := {"grill": INF, "table": INF, "post": INF, "laundry": INF}
	var ground_gap := 0.0
	var arm_low := INF
	var arm_high := -INF
	var knee_low := PI
	var last := {}
	var last_pos := dave.global_position
	var walked := 0.0
	var paused := 0.0
	var jump := 0.0
	var turn := 0.0
	var last_yaw := dave.rotation.y
	for i in int(seconds / STEP):
		dave.advance(STEP)
		var pos := dave.global_position
		var moved := Vector2(pos.x - last_pos.x, pos.z - last_pos.z)
		walked += moved.length()
		jump = maxf(jump, moved.length())
		turn = maxf(turn, absf(angle_difference(last_yaw, dave.rotation.y)))
		last_yaw = dave.rotation.y
		ground_gap = maxf(ground_gap, absf(pos.y - ground.call(pos.x, pos.z)))
		clearance.grill = minf(clearance.grill, Vector2(pos.x - 5.4, pos.z + 14.2).length())
		clearance.post = minf(clearance.post, Vector2(pos.x - 6.2, pos.z + 12.5).length())
		clearance.table = minf(clearance.table, Vector2(maxf(absf(pos.x - 5.6) - 1.1, 0.0), maxf(absf(pos.z + 10.4) - 0.55, 0.0)).length())
		clearance.laundry = minf(clearance.laundry, pos.z + 19.0)
		var full_speed: bool = moved.length() > dave.SPEED * STEP * 0.98
		if moved.length() < 0.0001:
			paused += STEP
		if full_speed:
			var forward := dave.global_transform.basis.z
			worst_facing = minf(worst_facing, Vector2(forward.x, forward.z).normalized().dot(moved.normalized()))
			var hand := dave.to_local(bone(sk, "Bip01 L Hand")).z
			arm_low = minf(arm_low, hand)
			arm_high = maxf(arm_high, hand)
			var hip := bone(sk, "Bip01 L Thigh")
			var knee := bone(sk, "Bip01 L Calf")
			var ankle := bone(sk, "Bip01 L Foot")
			knee_low = minf(knee_low, (hip - knee).angle_to(ankle - knee))
		# At any moment the lower of the two toe joints is the planted one: it must not travel over the ground.
		var toes := {}
		for side in ["L", "R"]:
			toes[side] = bone(sk, "Bip01 %s Toe0" % side)
		var planted: String = "L" if toes.L.y < toes.R.y else "R"
		if full_speed and last.has("planted") and last.planted == planted:
			var d: Vector3 = toes[planted] - last[planted]
			slip += Vector2(d.x, d.z).length()
		last = toes
		last["planted"] = planted
		last_pos = pos
	print("  walked %.1f m, planted feet slid %.2f m, arm swing %.2f m, tightest knee %.0f deg, clearance %s" % [walked, slip, arm_high - arm_low, rad_to_deg(knee_low), clearance])
	check(walked > 12.0, "he really walks around the yard")
	check(slip < walked * 0.12, "planted feet stay where they are")
	check(arm_high - arm_low > 0.25, "his arms swing")
	check(knee_low < deg_to_rad(140.0), "his knees bend")
	check(worst_facing > 0.97, "he faces the way he walks")
	check(ground_gap < 0.001, "he follows the ground")
	check(jump < dave.SPEED * STEP * 1.1, "he never jumps ahead")
	check(turn < 0.07, "he never snaps to a new direction")
	check(paused > 2.0, "he stops to look after the grill")
	check(clearance.grill > 0.75 and clearance.table > 0.35 and clearance.post > 0.5 and clearance.laundry > 1.0, "he goes around things, not through them")
	dave.free()

## Meshes in the real yard, at body height, may not cross his path. He may brush through grass and ferns.
func _yard() -> void:
	var scene: Node = load("res://scenes/homestead_main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var dave: BigDave = scene.find_child("BigDaveInLaw", true, false)
	check(dave != null, "Big Dave is in the yard")
	if dave == null:
		return
	var extras: Dictionary = {}
	for node in dave.find_children("*", "", true, false):
		if node.has_meta("extras") and node.get_meta("extras").has("stride"):
			extras = node.get_meta("extras")
	check(absf(extras.get("stride", 0.0) - BigDave.STRIDE_M) < 0.002, "STRIDE_M is the stride of the clip in the model (%s)" % extras.get("stride", "missing"))
	var yard: Node = dave
	while yard != null and not yard is HomesteadWorldBuilder:
		yard = yard.get_parent()
	check(yard != null and Vector2(yard._grill_pos.x, yard._grill_pos.z).distance_to(BigDave.GRILL) < 0.3, "the grill he looks after is where the yard put it")
	var textured := 0
	var cut_out := false
	for part: MeshInstance3D in dave.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i) as BaseMaterial3D
			if mat != null and mat.albedo_texture != null:
				textured += 1
				if mat.resource_name == "dave_hair":
					cut_out = mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	check(textured == 3, "his clothes, face and hair have their textures (%d of 3)" % textured)
	check(cut_out, "the gaps between his strands of hair are see-through")
	# The jumper and the hands share one sheet: sleeves end at row 835, the hands start below row 856.
	var sheet := (load("res://assets/models/bbq_big_dave_shirt_colour.png") as Texture2D).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	var stained := 0
	var bare := 0
	for x in 1024:
		for y in range(860, 1024):
			var px := sheet.get_pixel(x, y)
			if (x < 230 or x > 794) and px.r > 0.3 and px.g < px.r * 0.3:
				stained += 1
		for y in range(800, 834):
			var px := sheet.get_pixel(x, y)
			if ((x > 78 and x < 212) or (x > 811 and x < 945)) and px.g > px.r * 0.4:
				bare += 1
	check(stained == 0, "no jumper red on his hands (%d pixels)" % stained)
	check(bare == 0, "his cuffs are red all the way round (%d bare pixels)" % bare)
	var way: PackedVector2Array = []
	for i in 90:
		way.append(dave._path.sample_baked(dave._length * i / 90.0, true))
	var blocked := {}
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var label := "%s/%s" % [node.get_parent().name, node.name]
		if node.mesh == null or dave.is_ancestor_of(node) or label.contains("fern") or label.contains("grass"):
			continue
		var box := node.global_transform * node.mesh.get_aabb()
		if box.position.x > 6.0 or box.end.x < -2.0 or box.position.z > -9.0 or box.end.z < -19.0:
			continue
		for v in node.mesh.get_faces():
			var p: Vector3 = node.global_transform * v
			var height := p.y - HomesteadWorldBuilder.get_terrain_height(p.x, p.z)
			if height < 0.3 or height > 1.85 or blocked.has(label):
				continue
			for spot in way:
				if Vector2(p.x, p.z).distance_squared_to(spot) < 0.35 * 0.35:
					blocked[label] = "%.1f, %.1f" % [p.x, p.z]
					break
	check(blocked.is_empty(), "nothing solid stands in his way %s" % (blocked if blocked else ""))
	scene.queue_free()
	await process_frame
