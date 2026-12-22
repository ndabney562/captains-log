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

func _initialize() -> void:
	create_timer(50.0, true).timeout.connect(quit.bind(1))
	var yard: Node = load("res://scenes/homestead_main.tscn").instantiate()
	root.add_child(yard)
	for i in 4: await process_frame
	paused = false
	var md := yard.find_child("MissionDirector", true, false) as MissionDirector
	var pad: Vector3 = md.drone.spawn_transform.origin
	md.start_story_session(0)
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
	# The F key takes the same road as the button.
	md.start_story_session(0)
	await wait(10)
	md.drone.global_position = pad + Vector3(0.0, 50.0, 0.0)
	md.throne.waiting_for_supply = true
	await wait(5)
	hold(KEY_F, true)
	await wait(2)
	hold(KEY_F, false)
	await wait(15)
	check(not md.throne.is_active and md.drone.global_position.distance_to(pad) < 1.0, "F launches from the pad too (%.1f m away)" % md.drone.global_position.distance_to(pad))
	print("launch_tests: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(0 if _failed == 0 else 1)
