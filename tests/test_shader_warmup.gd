extends SceneTree
## A flight froze for about a second whenever something was drawn, or lit by a new kind of lamp, for the first
## time: the browser built its shader on the spot. Everything has to be drawn once behind the menu instead.

var _passed := 0
var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if ok: _passed += 1
	else: _failed += 1

func click_play(yard: Node) -> void:
	var at: Vector2 = yard.find_child("FPVHud", true, false)._start_btn.get_global_rect().get_center()
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	root.push_input(move, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = at
		click.global_position = at
		click.pressed = down
		root.push_input(click, true)

## A point of `g` that the warm-up should draw. The hills surround the yard, so the middle of their box is
## empty air: for them it is a corner of the surface that is both in the picture and in the spot lamp.
func point_of(g: GeometryInstance3D, warm: Node) -> Vector3:
	if g is MeshInstance3D and g.get_aabb().get_longest_axis_size() > warm.camera.size:
		for v: Vector3 in g.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			if warm.camera.is_position_in_frustum(g.global_transform * v) and lit(g.global_transform * v, warm):
				return g.global_transform * v
	return g.global_transform * g.get_aabb().get_center()

func lit(at: Vector3, warm: Node) -> bool:
	var ray: Vector3 = at - warm.spot.global_position
	return ray.length() <= warm.spot.spot_range and rad_to_deg(ray.angle_to(-warm.spot.global_basis.z)) <= warm.spot.spot_angle

func _initialize() -> void:
	create_timer(30.0, true).timeout.connect(quit.bind(1))  # a script error must not leave this running
	await process_frame  # the first frame sets the window back to its own size
	root.size = Vector2i(1704, 786)
	var yard: Node = load("res://scenes/homestead_main.tscn").instantiate()
	root.add_child(yard)
	await process_frame
	var warm := yard.find_child("ShaderWarmup", true, false)
	check(warm != null, "the yard starts a warm-up")
	if warm == null:
		print("%d passed, %d failed" % [_passed, _failed])
		quit(1)
		return
	# The yard is built step by step: a script error in the woods would leave out all that comes after them.
	var firs := 0
	for m: MultiMeshInstance3D in yard.find_children("*", "MultiMeshInstance3D", true, false):
		if m.multimesh.mesh in range(4).map(func(i): return ConiferBuilder.mesh(i)): firs += m.multimesh.instance_count
	check(firs >= 90, "the woods stand in the running yard (%d firs)" % firs)
	check(yard.find_child("Hills", true, false) != null and yard.find_child("BarnabyDog", true, false) != null, "and the hills and the barbecue after them are built")
	var effects := get_nodes_in_group("first_seen_in_flight")
	check(effects.any(func(n: Node) -> bool: return n is ChiliCan), "the chili can, first seen in chapter 4, is listed")
	check(effects.size() >= 6, "drop ring, paper, dust, rain, fireflies and motes are listed (%d)" % effects.size())
	var before := {}
	for n in effects: before[n] = warm.was_visible(n)

	var lamps_before: Dictionary = warm.lamps_before
	var cam: Camera3D = warm.camera
	var seen := 0
	var missed := PackedStringArray()
	var unlit := PackedStringArray()
	for g: GeometryInstance3D in yard.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g.get_aabb().size == Vector3.ZERO:
			continue
		var at := point_of(g, warm)
		if cam.is_position_in_frustum(at): seen += 1
		else: missed.append(g.name)
		if not lit(at, warm):
			unlit.append(g.name)
	check(seen > 50 and missed.is_empty(), "its camera sees the whole yard (%d seen, missed: %s)" % [seen, ", ".join(missed)])

	check(unlit.is_empty(), "its spot lamp reaches the whole yard (unlit: %s)" % ", ".join(unlit))

	var yard_lamps := yard.find_children("*", "Light3D", true, false).filter(func(l): return not l is DirectionalLight3D and l != warm.omni and l != warm.spot)
	var lit_before := yard_lamps.map(func(l): return lamps_before.get(l))
	var stray := {}
	click_play(yard)
	var hud: FPVHud = yard.find_child("FPVHud", true, false)
	check(hud.page_name == "title", "Play waits for the warm-up")
	var shown := {}
	var lamps := {}
	var burst: Node = warm.extra[0]
	var burst_mixes := {}
	for i in 120:
		if not is_instance_valid(warm) or warm.is_queued_for_deletion(): break
		for n in effects:
			if n.is_visible_in_tree() and (not n is GPUParticles3D or n.emitting): shown[n] = true
		var mix := "%s%s%s" % [warm.omni.visible, warm.spot.visible, warm.spot.visible and warm.spot.shadow_enabled]
		lamps[mix] = true
		if is_instance_valid(burst) and not burst.is_queued_for_deletion() and burst.emitting and not burst.one_shot: burst_mixes[mix] = true
		if i == 1: OS.delay_msec(1700)  # a slow browser stalls here, longer than a delivery's sparks last
		for l in yard_lamps:
			if l.is_visible_in_tree(): stray[l.name] = true
		await process_frame
	check(yard_lamps.size() >= 4 and stray.is_empty(), "the yard's own lamps are off meanwhile, or no lamp-free mix is drawn (still on: %s)" % ", ".join(stray.keys()))
	check(shown.size() == effects.size(), "every listed effect was drawn (%d of %d)" % [shown.size(), effects.size()])
	check(lamps.size() == 6, "with every mix of lamps (%d of 6)" % lamps.size())
	check(burst_mixes.size() == 6, "delivery sparks outlast a slow browser (%d of 6 mixes)" % burst_mixes.size())
	check(not is_instance_valid(warm), "it removes itself when done")
	await process_frame
	var left_on := PackedStringArray()
	for n in effects:
		if n.visible != before[n]: left_on.append(n.name)
	check(yard_lamps.map(func(l): return l.visible) == lit_before, "the yard's lamps are back as they were")
	check(left_on.is_empty(), "hidden effects are hidden again: %s" % ", ".join(left_on))
	check(yard.find_children("DeliveryBurst*", "", true, false).is_empty(), "no delivery sparks are left behind")
	click_play(yard)
	check(hud.page_name == "log", "Play works after it")
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
