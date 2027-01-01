extends SceneTree
## Verifies DroneController reset/focus hygiene and 90-second Rush item variety & scoring flow.

var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok:
		_failed += 1

func _initialize() -> void:
	create_timer(30.0, true).timeout.connect(quit.bind(1))
	await process_frame

	var scene: Node = load("res://scenes/homestead_main.tscn").instantiate()
	root.add_child(scene)
	for _i in 6:
		await process_frame

	var md := scene.get_node("MissionDirector") as MissionDirector
	var drone := md.drone
	var tmp_save := "user://test_rush_reset_stats.cfg"
	md.upgrades.save_path = tmp_save

	# 1. Drone reset hygiene & window focus-out capture release
	drone._pendulum_offset = Vector3(0.4, -0.2, 0.3)
	drone._pendulum_vel = Vector3(2.5, -1.0, 1.5)
	drone._scroll_alt_impulse = 0.8
	drone._was_on_target = true
	drone.is_target_locked = true
	drone.reset_to_pad()
	check(drone._pendulum_offset.is_equal_approx(Vector3(0.0, -drone.winch_length, 0.0)), "reset_to_pad restores resting pendulum offset")
	check(drone._pendulum_vel.is_equal_approx(Vector3.ZERO), "reset_to_pad zeroes pendulum velocity")
	check(is_zero_approx(drone._scroll_alt_impulse), "reset_to_pad clears scroll altitude impulse")
	check(not drone._was_on_target and not drone.is_target_locked, "reset_to_pad clears target lock flags")

	drone._mouse_captured = true
	drone._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	check(drone._mouse_captured == (not OS.has_feature("web")), "native desktop focus-out preserves _mouse_captured while web releases it")
	drone._mouse_captured = true
	drone._on_focus_out(true)
	check(not drone._mouse_captured, "web focus-out releases _mouse_captured so next click recaptures")

	# 2. 90-second Rush: no immediate repeat items across 25 picks
	md.start_rush()
	check(md.is_rush_mode and md.phase == "flying", "start_rush enters flying rush phase")
	check(md.current_req == md.items[0], "first rush errand starts with toilet paper")
	md.deliveries = 1
	var repeats := 0
	var prev := md.current_req
	for _k in 25:
		md._pick_next_request()
		if md.current_req == prev:
			repeats += 1
		prev = md.current_req
	check(repeats == 0, "rush _pick_next_request never repeats the same item back-to-back (repeats=%d)" % repeats)

	# 3. Rush delivery scoring, bullseye time bonus, streak cap (5), and weather progression (3 -> rain, 5 -> night)
	md.start_rush()
	var prev_time := md.rush_time_left
	var first_item := md.current_req
	first_item.is_on_table = false
	md._on_payload_landed(first_item, true, StoryChapters.OUTHOUSE)
	check(md.deliveries == 1 and md.rush_bullseyes == 1 and md.streak == 2, "moon delivery increments deliveries, bullseyes, and streak")
	check(md.rush_time_left > prev_time + 13.0, "moon delivery adds 14 seconds to rush timer")
	check(md.score > 0, "moon delivery awards points")

	for _d in 5:
		await process_frame
		var req := md.current_req
		req.is_on_table = false
		md._on_payload_landed(req, false, StoryChapters.OUTHOUSE)
	check(md.deliveries == 6, "completed 6 rush deliveries")
	check(md.streak == 5, "rush streak caps cleanly at 5")
	check(md.weather_idx == 2, "rush weather advances to night by delivery 5+")

	scene.queue_free()
	await process_frame
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))

	print("rush_and_drone_reset_tests: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(0 if _failed == 0 else 1)
