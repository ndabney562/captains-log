extends SceneTree
## Plays the story from the title to the next chapter the way a person would, without waiting for real time.

var _failed := 0
var md: MissionDirector
var hud: FPVHud
const SAVE := "user://test_flow.cfg"

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok: _failed += 1

func ticks(n: int) -> void:
	for i in n: await physics_frame

func reach_errand(i: int) -> void:
	md.throne.relief_pct = float(md.throne.chapter["errands"][i]["at"]) + 1.0
	md.throne._process(0.016)
	await ticks(2)

func deliver() -> void:
	md.launch_drone_from_throne()
	await ticks(2)
	md.drone.hook_item(md.current_req)
	await ticks(2)
	md.drone.global_position = md.goal_position() + Vector3(0.0, 3.0, 0.0)
	var item := md.current_req
	md.drone.release_cargo()
	if md.goal_place() == StoryChapters.OUTHOUSE: md.outhouse.payload_delivered.emit(item, false)
	else: item.global_position = md.goal_position()
	await ticks(3)

func _initialize() -> void:
	create_timer(80.0, true).timeout.connect(quit.bind(1))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var yard: Node = load("res://scenes/homestead_main.tscn").instantiate()
	root.add_child(yard)
	await process_frame
	md = yard.get_node("MissionDirector")
	hud = yard.get_node("FPVHud")
	md.upgrades.save_path = SAVE
	md.upgrades.chapters_done = 0
	md.upgrades.grades = {}
	md.upgrades.set("picks_owed", 0)
	for id: String in md.upgrades.unlocked: md.upgrades.unlocked[id] = false
	for i in 40: await process_frame
	md.throne.set_process(false)  # the test says when time passes inside

	md.show_title()
	await ticks(2)
	check(hud.page_name == "title" and md.drone.parked and md.title_cam.current, "the game opens on the title with the drone in the picture")
	check(md.drone.carried_item == null and md.items[0].global_position.distance_to(md.drone.global_position) < 1.2, "holding the toilet paper")
	hud.chapter_chosen.emit(0)
	await ticks(1)
	check(hud.page_name == "log", "Play opens the first page of the log")
	hud.log_closed.emit()
	await ticks(1)
	check(md.phase == "outhouse" and md.throne.is_active and hud.page_name == "", "Start puts you in the outhouse")

	await reach_errand(0)
	check(md.current_req.item_id == "tp" and md.throne.waiting_for_supply, "the first errand is toilet paper")
	md.launch_drone_from_throne()
	await ticks(3)
	check(md.phase == "flying" and not md.drone.parked and md.drone.global_position.y < 4.0, "Launch starts on the pad")
	check(hud._goal.text.contains("[b]toilet paper[/b]"), "the goal names it in gold")
	var redone := [0]
	var count := func() -> void: redone[0] += 1
	hud._tip.theme_changed.connect(count)
	hud._goal.finished.connect(count)
	await ticks(20)
	check(redone[0] == 0, "words that stay the same are not laid out again (%d times in 20 frames)" % redone[0])
	hud._tip.theme_changed.disconnect(count)
	hud._goal.finished.disconnect(count)
	var before := md.throne.composure_pct
	await ticks(60)
	check(md.throne.composure_pct < before, "dignity runs down while you fly")

	# Spilled or soaked in the air: the drone lets go, so another can be picked up.
	md.drone.hook_item(md.current_req)
	md.current_req.ruined.emit(md.current_req, "soaked")
	md.current_req.respawn_to_table()
	await ticks(1)
	check(md.drone.carried_item == null, "a load ruined in the air lets go of the drone")
	var was_touch: bool = hud.touch
	md.drone.carried_item = md.current_req
	md.drone.is_target_locked = true
	md._seen_now = false
	hud.touch = false
	var drops := InputMap.action_get_events("winch_action").filter(func(e: InputEvent) -> bool: return e is InputEventKey).map(func(e: InputEventKey) -> String: return "Press %s to drop" % OS.get_keycode_string(e.keycode if e.keycode != 0 else e.physical_keycode))
	check(drops.any(func(words: String) -> bool: return md._tip().contains(words)), "over the outhouse the hint names a key that drops: %s" % md._tip())
	hud.touch = was_touch
	md.drone.carried_item = null
	md.drone.is_target_locked = false

	var can: PayloadItem = md.items.filter(func(it: PayloadItem) -> bool: return it.item_id == "chili")[0]
	check(not can.visible and can.collision_layer == 0, "the chili can is not on the table before its chapter, to see or to hit")
	await ticks(200)
	check(can.global_position.is_equal_approx(can.home_transform.origin), "and it has not fallen while it was put away")
	# A lost item comes back to the table, more than once.
	for how in ["mud", "lost"]:
		md.drone.hook_item(md.current_req)
		md.drone.release_cargo()
		if how == "mud": md.current_req.ruin_in_mud()
		else:
			md.current_req.global_position = Vector3(12, 0.3, -20)
			md._loose_time = 99.0
		await ticks(2)
		check(md.current_req.is_on_table, "toilet paper that is %s goes back on the table" % ("ruined" if how == "mud" else "dropped in the grass"))

	md.drone.hook_item(md.current_req)
	await ticks(1)
	md.throne.lose_dignity(200.0)
	await ticks(2)
	check(hud.page_name == "caught" and md.drone.parked, "no dignity left: caught, and the drone stops")
	hud.retry_chosen.emit()
	await ticks(2)
	check(md.phase == "outhouse" and md.throne.composure_pct == 100.0 and md.drone.carried_item == null and md.items[0].is_on_table and md.throne.relief_pct < 1.0, "Try again starts the chapter clean")

	await reach_errand(0)
	await deliver()
	check(md.phase == "outhouse" and not md.throne.waiting_for_supply and md.drone.parked, "a delivery brings you back inside")
	hud.reply_pressed.emit(0)  # no text on screen: nothing to answer
	md.throne.text = StoryChapters.TEXTS[0]
	md.throne.text_alert_active = true
	# Use direct throne.send_reply (same path as 1/2 and T/Y keyboard shortcuts) and verify immediate persistence
	md.throne.send_reply(1)
	var mid_check := UpgradeManager.new()
	mid_check.save_path = SAVE
	mid_check.load_stats()
	check(mid_check.texts_answered == 1, "keyboard/direct text reply saves texts_answered immediately")
	mid_check.free()
	# Simulate an indoor door-knock sighting (not a drone sighting): Ghost of the Yard must still unlock
	md.throne.times_seen = 1
	md.throne.relief_pct = 100.0
	md.throne._process(0.016)
	await ticks(2)
	check(hud.page_name == "end" and md.upgrades.chapters_done == 1, "full relief ends the chapter and saves it")
	check(bool(md.upgrades.achievements.get("ach_ghost_of_the_yard", false)), "winning with 0 drone sightings unlocks Ghost of the Yard even after an indoor knock sighting")
	# Closing the game on this page must not lose the free upgrade or earned achievements.
	var again := UpgradeManager.new()
	again.save_path = SAVE
	again.load_stats()
	check(again.get("picks_owed") == 1, "the free upgrade is saved with the chapter")
	check(bool(again.achievements.get("ach_ghost_of_the_yard", false)) and again.texts_answered == 1 and "brisket" in again.won_chapter_ids, "earned achievement, text count, and won chapter id persist")
	again.free()
	# A save from before picks were kept: three chapters done, one upgrade fitted; legacy wins seed won_chapter_ids.
	var old := ConfigFile.new()
	old.set_value("story", "chapters_done", 3)
	old.set_value("upgrades", UpgradeManager.CATALOG[0]["id"], true)
	old.save("user://test_old_save.cfg")
	var older := UpgradeManager.new()
	older.save_path = "user://test_old_save.cfg"
	older.load_stats()
	check(older.picks_owed == 2 and "coffee" in older.won_chapter_ids, "an older save gets back its upgrades and seeds won_chapter_ids")
	older.free()
	DirAccess.remove_absolute("user://test_old_save.cfg")
	hud.title_chosen.emit()
	await ticks(1)
	hud.chapter_chosen.emit(1)
	await ticks(1)
	check(hud.page_name == "upgrades", "leaving first, you still pick an upgrade before the next chapter")
	hud.upgrade_chosen.emit(1)
	await ticks(1)
	check(md.drone.upgrade_waterproof and hud.page_name == "log", "it is fitted, and the next page opens")
	check(md.chapter_i == 1 and md.upgrades.get("picks_owed") == 0, "the page of the chapter you chose, and nothing more is owed")
	var said := StoryChapters.TEXTS[0]["replies"][1]["later"] as String
	var seen := false
	for l: Label in hud._page.find_children("*", "Label", true, false): seen = seen or l.text == said
	check(seen, "the excuse you texted comes back on it")

	# Turning the phone while Push is held throws the old button away.
	hud.log_closed.emit()
	await ticks(1)
	md.throne.waiting_for_supply = false
	md.throne.set_pushing(true)
	hud._rebuild()
	check(not md.throne.is_pushing, "turning the phone lets go of Push")
	# A chapter you already finished does not hand out a second upgrade.
	md.open_chapter(0)
	hud.log_closed.emit()
	await ticks(1)
	md.throne.session_completed.emit()
	await ticks(1)
	hud.next_chosen.emit()
	await ticks(1)
	check(hud.page_name == "log" and md.chapter_i == 1, "playing a finished chapter again goes on without a free upgrade (%s)" % hud.page_name)

	hud.log_closed.emit()
	await ticks(1)
	await reach_errand(0)
	md.launch_drone_from_throne()
	var dave: BigDave = yard.find_child("BigDaveInLaw", true, false)
	dave.set_process(false)
	dave.rotation.y = 0.0
	md.drone.freeze = true
	md.drone.global_position = dave.position + Vector3(0, 4, 6)
	await ticks(8)
	check(md.throne.times_seen == 1 and md.throne.inlaw_suspicion_pct >= 20.0, "Big Dave spots a high drone in front of him, once (%d, %.0f%%)" % [md.throne.times_seen, md.throne.inlaw_suspicion_pct])
	md.drone.global_position = dave.position + Vector3(0, 1.4, 6)
	await ticks(8)
	var s := md.throne.inlaw_suspicion_pct
	await ticks(8)
	check(md.throne.inlaw_suspicion_pct <= s, "staying low hides it")
	# Relative sight-floor check on raised ground: world y > 2.2 still counts when below Dave + HIDDEN_BELOW_M
	var saved_dave_pos := dave.position
	dave.position = saved_dave_pos + Vector3(0, 2.0, 0)
	md.drone.global_position = dave.global_position + Vector3(0, 1.4, 3.0)
	md._step_sighting(1.6)
	md._step_sighting(1.6)
	check(bool(md.upgrades.achievements.get("ach_low_altitude", false)), "low pass beneath Dave's relative sight floor on raised ground unlocks Under the Tongs")
	dave.position = saved_dave_pos
	dave.set_process(true)

	# The chili chapter: another place to deliver to, against the clock.
	md.open_chapter(3)
	hud.log_closed.emit()
	await ticks(1)
	await reach_errand(0)
	check(md.current_req.item_id == "chili" and md.current_req.visible and md.goal_place() == StoryChapters.CHILI_TABLE, "the chili goes to the picnic table")
	check(md.current_req.collision_layer == 2, "and in its chapter the can is solid")
	await deliver()
	check(md.phase == "outhouse" and md.throne._errand_i == 1, "dropping it there counts")
	md.begin_chapter(3)
	await reach_errand(0)
	md.launch_drone_from_throne()
	md.errand_left = 0.01
	await ticks(3)
	check(hud.page_name == "caught" and md.caught_reason == "late", "too late for the judges: caught")

	for i in [2, 4]:
		md.begin_chapter(i)
		check(md.weather_idx == int(StoryChapters.at(i)["weather"]), "chapter %d has its own weather" % (i + 1))
		for e in StoryChapters.at(i)["errands"].size():
			await reach_errand(e)
			await deliver()
		check(md.throne.errand().is_empty() and md.phase == "outhouse", "chapter %d can be finished" % (i + 1))

	# Pausing in the middle of a knock, then leaving.
	md.throne.door_knock_active = true
	hud.show_pause()
	check(paused and hud.page_name == "pause", "Pause works during a knock")
	hud._unpause()
	hud.title_chosen.emit()
	await ticks(2)
	check(not paused and md.phase == "title" and not md.throne.is_active and not md.throne.door_knock_active, "Leave goes back to the title")

	hud.rush_chosen.emit()
	await ticks(3)
	md.drone.hook_item(md.items[0])
	await ticks(20)
	var trail := md.drone.get_node("PaperTrail") as MeshInstance3D
	check(trail.visible and trail.mesh.get_aabb().size.length() < 1.4, "a short tail of paper hangs off the roll")
	md.drone.release_cargo()
	await ticks(2)
	check(not trail.visible, "and goes with it when dropped")
	check(md.phase == "flying" and md.is_rush_mode and not md.drone.parked, "the 90-second rush starts in the air")
	md.throne.lose_dignity(0.0)
	md.rush_time_left = 0.01
	await ticks(3)
	check(hud.page_name == "rush_end" and md.drone.parked, "and ends when the time is up")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("chapter_flow_tests: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(0 if _failed == 0 else 1)
