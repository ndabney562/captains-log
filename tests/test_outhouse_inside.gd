extends SceneTree
## The inside of the outhouse is built from the yard's own boards, lets the yard show through the gaps and the
## moon, and stands in for the outside while the camera is in it.

var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok: _failed += 1

func _initialize() -> void:
	create_timer(40.0, true).timeout.connect(quit.bind(1))
	await process_frame
	var yard: Node = load("res://scenes/homestead_main.tscn").instantiate()
	root.add_child(yard)
	await process_frame
	await process_frame
	var throne: ThroneRoomController = yard.get_node("MissionDirector").throne
	var outside: Node3D = yard.get_node("Outhouse")
	var boards: Texture2D = load("res://assets/textures/wood_planks/albedo.jpg")
	var room: Node = throne.find_child("OuthouseInterior", true, false)
	check(room != null, "the inside is there")
	if room == null:
		quit(1)
		return
	for part in ["Walls", "Door"]:
		var m := room.find_child(part, true, false) as MeshInstance3D
		check(m != null and (m.material_override as StandardMaterial3D).albedo_texture == boards, "%s: the yard's own boards" % part)
	check(outside.visible, "from the yard the outhouse is seen from outside")
	throne.enter_throne_view()
	check(not outside.visible, "sitting inside, only the inside is drawn")
	var door := room.find_child("Door", true, false) as Node3D
	var still := door.position
	throne.door_knock_active = true
	var moved := false
	for i in 6:
		throne._time += 0.013
		throne._rattle_door()
		moved = moved or not door.position.is_equal_approx(still)
	check(moved, "a knock rattles the door")
	# Holding Push when the knock comes: the button hides, so its release never arrives.
	throne.door_knock_active = false
	throne.is_active = true
	throne.waiting_for_supply = false
	throne.text_alert_active = false
	throne.set_pushing(true)
	throne._knock_cd = 0.0
	throne._step_knock(0.1)
	check(throne.door_knock_active and not throne.is_pushing, "a knock ends the push you were holding")
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	Input.parse_input_event(space)
	Input.flush_buffered_events()
	check(Input.is_key_pressed(KEY_SPACE), "Space is held for the next check")
	throne.strain_pct = 40.0
	throne.door_knock_timer = 5.0
	throne._process(0.1)
	check(throne.strain_pct < 40.0 and not throne.is_straining, "holding Space does not push through a knock either")
	space = space.duplicate()
	space.pressed = false
	Input.parse_input_event(space)
	Input.flush_buffered_events()
	throne.door_knock_active = false
	throne._rattle_door()
	check(door.position.is_equal_approx(still), "and it hangs still after")
	throne.exit_to_drone_view()
	check(outside.visible, "flying again, the outhouse is back")
	var moon := OuthouseInterior.moon()
	check(not Geometry2D.is_point_in_polygon(Vector2(0.12, 2.08), moon) and Geometry2D.is_point_in_polygon(Vector2(-0.2, 2.06), moon), "the opening is a moon")
	var open := true
	for board: PackedVector2Array in OuthouseInterior.door_boards():
		if Geometry2D.is_point_in_polygon(Vector2(-0.18, 2.06), board): open = false
	check(open, "you can see out through it")
	var glow := yard.find_child("MoonGlow", true, false) as MeshInstance3D
	check(glow != null and not glow.mesh is QuadMesh, "from outside a moon glows on the door, not a square")
	var tri := glow.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
	check((tri[1] - tri[0]).cross(tri[2] - tri[0]).z < 0.0, "and it faces the yard, so from inside you see out")
	print("outhouse_inside: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(0 if _failed == 0 else 1)
