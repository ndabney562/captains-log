extends SceneTree
## The rules of the five chapters: what each asks for, how you get caught, what Big Dave can see, what is saved.

const ITEMS := ["tp", "plunger", "phone", "spray", "coffee", "chili"]
var _failed := 0
var _caught: Array[String] = []

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok: _failed += 1

func new_throne() -> ThroneRoomController:
	var t := ThroneRoomController.new()
	root.add_child(t)
	t.caught.connect(func(why: String) -> void: _caught.append(why))
	_caught.clear()
	return t

func _initialize() -> void:
	create_timer(20.0, true).timeout.connect(quit.bind(1))
	await process_frame
	check(StoryChapters.count() == 8, "there are eight chapters (1:10 pm through midnight)")
	for i in StoryChapters.count():
		var ch := StoryChapters.at(i)
		var last := 0.0
		var good := true
		for e: Dictionary in ch["errands"]:
			good = good and e["item"] in ITEMS and float(e["at"]) > last and float(e["at"]) < 100.0
			good = good and str(e["goal"]).count("*") == 2 and str(e["fetch"]).count("*") == 2 and not str(e["why"]).is_empty()
			last = float(e["at"])
		check(good and ch["errands"].size() > 0, "%s: errands ask for real items in order" % ch["title"])
		for reason in ["seen", "dignity"]:
			check(StoryChapters.caught_line(reason, i).length() > 20, "%s: has a line for being caught (%s)" % [ch["title"], reason])
	check(StoryChapters.caught_line("late", 3) != StoryChapters.caught_line("dignity", 3), "being late to the contest has its own line")
	for ch_idx in [5, 6, 7]:
		check(StoryChapters.caught_line("late", ch_idx) != StoryChapters.caught_line("dignity", ch_idx), "chapter %d has its own late caught line" % (ch_idx + 1))
	check(StoryChapters.TEXTS.size() >= 10, "at least 10 family text dilemmas are registered")
	var ch0_texts := StoryChapters.texts_for_chapter(0)
	var ch0_leaked := false
	for t in ch0_texts:
		if int(t.get("min_chapter", 0)) > 0 or str(t.get("body", "")).contains("mortar"):
			ch0_leaked = true
	check(not ch0_leaked and ch0_texts.size() >= 4, "chapter 1 text pool gates later-chapter texts (no fireworks spoilers)")
	check(StoryChapters.KNOCKS["dave"].size() >= 8 and StoryChapters.BIG_DAVE_BARKS.size() == 3, "Big Dave knocks and barks are populated")
	var all_ids: Array = []
	for ch in StoryChapters.LIST:
		all_ids.append(ch["id"])
	var ach := StoryChapters.evaluate_achievements({
		"won": true,
		"chapter_id": "leftovers",
		"times_seen": 0,
		"grades": {0: "A", 1: "A", 2: "A", 3: "A", 4: "A"},
		"chili_swapped": true,
		"chili_remaining_s": 30.0,
		"battery": 7.5,
		"won_ids": all_ids,
		"texts_answered": 10,
		"stealth_near_dave_s": 3.5,
	})
	check(ach.size() == StoryChapters.ACHIEVEMENTS.size() and StoryChapters.ACHIEVEMENTS.size() == 8, "all 8 achievements evaluate and unlock cleanly (%d)" % ach.size())
	var none_ach := StoryChapters.evaluate_achievements({"won": false, "times_seen": 2, "battery": 50.0})
	check(none_ach.is_empty(), "empty/failed run unlocks zero achievements")
	check(StoryChapters.clock(72.4) == "1:12" and StoryChapters.seen_words(1) == "Seen by in-laws once", "times and sightings read as words")

	var t := new_throne()
	t.start_chapter(0)
	t.add_inlaw_suspicion(60.0)
	check(_caught.is_empty(), "some suspicion is survivable")
	t.add_inlaw_suspicion(60.0)
	t.add_inlaw_suspicion(60.0)
	check(_caught == ["seen"], "full suspicion gets you caught, once %s" % [_caught])
	t.start_chapter(0)
	check(t.composure_pct == 100.0 and t.inlaw_suspicion_pct == 0.0, "trying again starts clean")
	_caught.clear()
	t.lose_dignity(40.0)
	t.lose_dignity(80.0)
	t.lose_dignity(10.0)
	check(_caught == ["dignity"], "no dignity left gets you caught, once %s" % [_caught])
	t.start_chapter(1)
	t.is_active = true
	t.relief_pct = 36.0
	t._process(0.016)
	check(t.waiting_for_supply and t.errand()["item"] == "tp", "relief calls for the chapter's first errand")
	t.on_supply_delivered(false)
	t.relief_pct = 73.0
	t._process(0.016)
	check(t.waiting_for_supply and t.errand()["item"] == "spray", "and then for its second")
	t.on_supply_delivered(false)
	var done := [false]
	t.session_completed.connect(func() -> void: done[0] = true)
	t.relief_pct = 100.0
	t._process(0.016)
	check(done[0], "and full relief ends the chapter")
	t.free()

	var dave := BigDave.new()
	root.add_child(dave)
	dave.set_process(false)
	dave.position = Vector3(2.0, 0.0, -14.0)
	dave.rotation.y = 0.0  # facing +z
	check(dave.can_see(Vector3(2.0, 4.0, -6.0)), "Big Dave sees a drone in front of him")
	check(not dave.can_see(Vector3(2.0, 1.6, -6.0)), "but not one that stays low")
	check(not dave.can_see(Vector3(2.0, 4.0, -22.0)), "or one behind him")
	check(not dave.can_see(Vector3(2.0, 4.0, 9.0)), "or one far away")
	dave.free()

	var path := "user://test_story.cfg"
	var old := ConfigFile.new()
	old.set_value("settings", "base_fov", 95.0)
	old.set_value("upgrades", "waterproof", true)
	old.save(path)
	var u := UpgradeManager.new()
	u.save_path = path
	u.load_stats()
	check(u.chapters_done == 0 and u.base_fov == 95.0 and u.has_upgrade("waterproof"), "an old save starts at chapter one and keeps its settings")
	u.finish_chapter(0, "B")
	u.finish_chapter(0, "C")
	u.last_excuse_line = "Eleven people."
	check(u.grant(0) and not u.grant(0), "an upgrade can be picked once")
	var u2 := UpgradeManager.new()
	u2.save_path = path
	u2.load_stats()
	check(u2.chapters_done == 1 and u2.grades.get(0) == "B" and u2.last_excuse_line == "Eleven people." and u2.has_upgrade("lipo_6s"), "progress, best grade, excuse and upgrade are saved")
	u.free()
	u2.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("story_tests: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(0 if _failed == 0 else 1)
