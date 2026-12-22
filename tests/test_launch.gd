extends SceneTree
## Pushing with Space also flew the parked drone, so a launch could start 50 m up in the air.

var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok: _failed += 1

func hold(key: Key, down: bool) -> void:
	var k := InputEventKey.new()
	k.keycode = key
	k.physical_keycode = key
	k.pressed = down
	Input.parse_input_event(k)

func hold_space(down: bool) -> void:
	hold(KEY_SPACE, down)

func wait(steps: int) -> void:
	for i in steps: await physics_frame

func _launch(md: MissionDirector) -> void:
	md.throne.waiting_for_supply = true
	md.launch_drone_from_throne()

func _initialize() -> void:
	create_timer(50.0, true).timeout.connect(quit.bind(1))
	var yard: Node = load("res://scenes/homestead_main.tscn").instantiate()
	root.add_child(yard)
	for i in 4: await process_frame
	paused = false
	var md := yard.find_child("MissionDirector", true, false) as MissionDirector
	var pad: Vector3 = md.drone.spawn_transform.origin
	md.begin_chapter(0)
	await wait(30)
	hold_space(true)
	await wait(180)
	check(md.drone.global_position.distance_to(pad) < 1.0, "pushing does not move the parked drone (%.1f m away)" % md.drone.global_position.distance_to(pad))
	hold_space(false)
	await wait(5)
	# However far it got, a launch starts on the pad.
	md.drone.global_position = pad + Vector3(20.0, 30.0, -12.0)
	await wait(5)
	md.launch_drone_from_throne()
	await wait(15)
	check(md.drone.global_position.distance_to(pad) < 1.0, "a launch starts on the pad (%.1f m away)" % md.drone.global_position.distance_to(pad))
	var before: float = md.drone.global_position.y
	hold_space(true)
	await wait(60)
	hold_space(false)
	check(md.drone.global_position.y > before + 1.0, "and then it climbs when asked")
	# Still holding Space from pushing is not asking to climb.
	md.begin_chapter(0)
	hold_space(true)
	await wait(10)
	_launch(md)
	await wait(60)
	check(md.drone.global_position.y < pad.y + 0.6, "Space held since pushing does not climb at launch (%.1f m up)" % (md.drone.global_position.y - pad.y))
	hold_space(false)
	await wait(5)
	before = md.drone.global_position.y
	hold_space(true)
	await wait(60)
	hold_space(false)
	check(md.drone.global_position.y > before + 1.0, "pressing it again does")
	# Coming back from a pause, the first jump of the mouse is not a turn.
	md.drone._mouse_grace = 0.0
	md.hud.touch = false
	md.hud.show_pause()
	md.hud.resume()
	check(md.drone._mouse_grace > 0.2, "resuming ignores the first jump of the mouse")
	# The F key takes the same road as the button.
	md.begin_chapter(0)
	await wait(10)
	md.drone.global_position = pad + Vector3(0.0, 50.0, 0.0)
	md.throne.waiting_for_supply = true
	await wait(5)
	hold(KEY_F, true)
	await wait(2)
	hold(KEY_F, false)
	await wait(15)
	check(not md.throne.is_active and md.drone.global_position.distance_to(pad) < 1.0, "F launches from the pad too (%.1f m away)" % md.drone.global_position.distance_to(pad))
	# The camera behind the drone keeps it in the picture.
	for turn: float in [PI * 0.5, PI, -PI * 0.75]:
		md.launch_drone_from_throne()
		md.drone.global_position = Vector3(0.0, 9.0, -8.0)
		md.drone.yaw_rad = turn
		await wait(70)
		var spot: Vector3 = md.drone.chase_cam.to_local(md.drone.global_position)
		check(spot.z < -1.2 and absf(spot.x) < 0.8, "turning %d degrees keeps the drone in front of the camera %s" % [rad_to_deg(turn), spot])
	md.launch_drone_from_throne()
	md.drone.yaw_rad = 0.0
	var table: Vector3 = md.current_req.home_transform.origin
	for i in 70:
		md.drone.global_position = Vector3(table.x, 0.4, table.z - 1.2)
		await wait(1)
	var ray := PhysicsRayQueryParameters3D.create(md.drone.chase_cam.global_position, md.drone.global_position + Vector3.UP * 0.2, 1, [md.drone.get_rid()])
	var seen: bool = md.drone.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	check(seen, "the camera looks over the table, not at its back")
	check(UiLook.is_touch(false, true) and UiLook.is_touch(true, false), "a finger-first screen gets the flight buttons, also an iPad that says it is a Mac")
	check(not UiLook.is_touch(false, false), "a laptop with a mouse does not, even if its screen takes touch")
	var buttons := md.drone._touch_hud
	buttons.enabled_ui = false
	var tap := InputEventScreenTouch.new()
	tap.pressed = true
	tap.position = Vector2(5, 5)
	buttons._input(tap)
	check(buttons.enabled_ui and md.hud.touch, "until someone touches it")
	print("launch_tests: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(0 if _failed == 0 else 1)
