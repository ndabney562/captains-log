extends SceneTree
## Every screen on a phone held sideways, a phone held upright and a desktop: nothing off the edge, nothing on
## top of something else, and every button big enough for a thumb.

const SIZES := [Vector2i(852, 393), Vector2i(1920, 1080), Vector2i(390, 844), Vector2i(667, 375)]
var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok: _failed += 1

func shown(root_node: Node) -> Array[Control]:
	var out: Array[Control] = []
	for c: Control in root_node.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or c.is_queued_for_deletion(): continue
		if c is ScrollBar: continue
		if c is Label and c.text.strip_edges() == "": continue
		if c is BaseButton or c is Label or c is RichTextLabel or c is Range: out.append(c)
	return out

func _enclosing_scroll(c: Control) -> ScrollContainer:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return p as ScrollContainer
		p = p.get_parent()
	return null

func look(where: String, root_node: Node, screen: Vector2) -> void:
	var off := PackedStringArray()
	var small := PackedStringArray()
	var over := PackedStringArray()
	var all := shown(root_node)
	for sc: Control in root_node.find_children("*", "ScrollContainer", true, false):
		if sc.is_visible_in_tree() and not sc.is_queued_for_deletion():
			var sr := sc.get_global_rect()
			if not Rect2(Vector2.ZERO, screen).grow(0.6).encloses(sr):
				off.append("ScrollContainer %s" % sr)
	for c in all:
		var r := c.get_global_rect()
		var sc := _enclosing_scroll(c)
		var tag := "%s '%s' %s" % [c.get_class(), str(c.get("text")).left(20), r]
		if sc == null and not Rect2(Vector2.ZERO, screen).grow(0.6).encloses(r): off.append(tag)
		if (c is BaseButton or c is Slider) and (r.size.x < 43.9 or r.size.y < 43.9): small.append(tag)
		var cr := r.intersection(sc.get_global_rect()) if sc != null else r
		if cr.size.x <= 1.0 or cr.size.y <= 1.0: continue
		for d in all:
			if c == d or c.is_ancestor_of(d) or d.is_ancestor_of(c): continue
			var dsc := _enclosing_scroll(d)
			var dr := d.get_global_rect()
			var dcr := dr.intersection(dsc.get_global_rect()) if dsc != null else dr
			if dcr.size.x <= 1.0 or dcr.size.y <= 1.0: continue
			if c.get_instance_id() < d.get_instance_id() and cr.grow(-1).intersects(dcr.grow(-1)): over.append("%s + %s" % [tag, str(d.get("text")).left(20)])
	check(off.is_empty() and small.is_empty() and over.is_empty(), "%s %s" % [where, "" if off.is_empty() and small.is_empty() and over.is_empty() else "off: %s small: %s over: %s" % [off, small, over]])

func _initialize() -> void:
	create_timer(60.0, true).timeout.connect(quit.bind(1))
	await process_frame
	var up := UpgradeManager.new()
	up.save_path = "user://test_screens.cfg"
	up.grades = {0: "A", 1: "B"}
	for size: Vector2i in SIZES:
		root.size = size
		var hud: FPVHud = load("res://scenes/fpv_hud.tscn").instantiate()
		hud.upgrades = up
		root.add_child(hud)
		hud.touch = size.x < 1000
		hud._refit()
		await process_frame
		await process_frame
		var screen := root.get_visible_rect().size
		var pages := {
			"title": hud.show_title.bind(1), "chapters": hud.show_chapters.bind(4), "settings": hud.show_settings.bind(hud.show_title.bind(1)),
			"upgrades": hud.show_upgrades.bind({"waterproof": true}),
			"rush end": hud.show_rush_end.bind({"score": 12450, "deliveries": 7, "bullseyes": 2, "is_new_best": false, "best_score": 14000}),
			"daily end": hud.show_rush_end.bind({"score": 5200, "deliveries": 4, "bullseyes": 1, "is_new_best": true, "best_score": 5200, "mode": "daily", "cleared": true, "daily_streak": 4, "modifiers": ["Dead Calm, Heavy Cargo", "Sweeping Porch Floodlight", "Zero-Sighting Stealth Bonus"]}),
			"endless end": hud.show_rush_end.bind({"score": 9850, "deliveries": 14, "bullseyes": 5, "is_new_best": true, "best_score": 9850, "mode": "endless", "endless_wave": 5, "endless_best_streak": 5}),
			"pause": hud._pause_page}
		for i in StoryChapters.count():
			var later := ""
			for t in StoryChapters.TEXTS:
				for r in t["replies"]: later = r["later"] if r["later"].length() > later.length() else later
			pages["log %d" % (i + 1)] = hud.show_log_page.bind(i, later)
			pages["end %d" % (i + 1)] = hud.show_chapter_end.bind({"line": StoryChapters.at(i)["won"], "seconds": 192.0, "seen": 3, "grade": "B", "next": "" if i == StoryChapters.count() - 1 else StoryChapters.at(i + 1)["title"], "achievements": ["Ghost of the Yard"] if i == 0 else []})
			pages["caught %d" % (i + 1)] = hud.show_caught.bind({"line": StoryChapters.caught_line("late", i), "seconds": 192.0, "seen": 3})
		for p: String in pages:
			pages[p].call()
			for i in 3: await process_frame
			look("%s %s" % [size, p], hud._page, screen)
		hud.close_page()
		var touch_hud := MobileTouchHud.new()
		root.add_child(touch_hud)
		touch_hud.enabled_ui = hud.touch
		var play := {"dignity": 40.0, "suspicion": 60.0, "relief": 40.0, "battery": 30.0}
		for i in StoryChapters.count():
			for e: Dictionary in StoryChapters.at(i)["errands"]:
				for g in ["goal", "fetch"]:
					hud.update_telemetry(play.merged({"phase": "flying", "goal": e[g], "tip": MissionDirector.LONGEST_TIP, "alert": true, "goal_pos": Vector3.ZERO}))
					hud.show_line(MissionDirector.MUD_RUIN_QUOTES[0], true)
					touch_hud.force_show(hud.touch)
					for f in 2: await process_frame
					hud._place_arrow()
					var holder := Node.new()
					look("%s flying %s %s" % [size, e["item"], g], root, screen)
					holder.free()
				hud.update_telemetry(play.merged({"phase": "outhouse", "waiting": true, "why": e["why"]}))
				touch_hud.force_show(false)
				for f in 2: await process_frame
				look("%s waiting for %s" % [size, e["item"]], root, screen)
		hud.update_telemetry(play.merged({"phase": "flying", "rush": true, "rush_time": 45.0, "goal": "Get the *toilet paper* to the outhouse.", "tip": "1200 points   ×3", "challenge_summary": "Daily · ×1.85\nDead Calm, Heavy Cargo · Sweeping Porch Floodlight · Zero-Sighting Stealth Bonus", "alert": false, "goal_pos": Vector3.ZERO}))
		touch_hud.force_show(hud.touch)
		for f in 2: await process_frame
		look("%s flying daily challenge" % size, root, screen)
		touch_hud.force_show(false)
		hud.update_telemetry(play.merged({"phase": "outhouse", "strain": 50.0, "pushing": true}))
		for f in 2: await process_frame
		look("%s pushing" % size, root, screen)
		for who: String in StoryChapters.KNOCKS:
			hud.update_telemetry(play.merged({"phase": "outhouse", "knock": true, "knock_quote": StoryChapters.KNOCKS[who][3], "knock_left": 0.5}))
			for f in 2: await process_frame
			look("%s knock %s" % [size, who], root, screen)
		for t: Dictionary in StoryChapters.TEXTS:
			hud.update_telemetry(play.merged({"phase": "outhouse", "strain": 20.0, "text": true, "text_from": t["from"], "text_body": t["body"], "text_left": 0.5, "replies": t["replies"]}))
			for f in 3: await process_frame
			look("%s text from %s" % [size, t["from"]], root, screen)
		hud.free()
		touch_hud.free()
		await process_frame
	var full_grades := {}
	for gi in StoryChapters.count():
		full_grades[gi] = "A"
	up.grades = full_grades
	for small_size: Vector2i in [Vector2i(600, 800), Vector2i(480, 420), Vector2i(390, 420), Vector2i(320, 420)]:
		root.size = small_size
		var shud: FPVHud = load("res://scenes/fpv_hud.tscn").instantiate()
		shud.upgrades = up
		root.add_child(shud)
		shud.touch = small_size.x < 500
		shud._refit()
		await process_frame
		await process_frame
		shud.show_chapters(StoryChapters.count() - 1)
		for f in 3: await process_frame
		look("%s chapters" % small_size, root, root.get_visible_rect().size)
		if small_size == Vector2i(390, 420):
			shud.close_page()
			var stouch := MobileTouchHud.new()
			root.add_child(stouch)
			stouch.enabled_ui = true
			shud.update_telemetry({"phase": "flying", "rush": true, "rush_time": 45.0, "dignity": 40.0, "suspicion": 60.0, "relief": 40.0, "battery": 30.0, "goal": "Get the *toilet paper* to the outhouse.", "tip": "1200 points   ×3", "challenge_summary": "Daily · ×1.85\nDead Calm, Heavy Cargo · Sweeping Porch Floodlight", "alert": false, "goal_pos": Vector3.ZERO})
			shud.show_line(MissionDirector.MUD_RUIN_QUOTES[0], true)
			stouch.force_show(true)
			for f in 2: await process_frame
			look("%s flying daily challenge" % small_size, root, root.get_visible_rect().size)
			stouch.free()
		shud.free()
		await process_frame
	# Tiny 320x160 window forces scroll overflow on Chapter 8 with 3 unlocks: button stays pinned & visible, summary scrolls by keyboard
	root.size = Vector2i(320, 160)
	var thud: FPVHud = load("res://scenes/fpv_hud.tscn").instantiate()
	thud.upgrades = up
	root.add_child(thud)
	thud.touch = true
	thud._refit()
	await process_frame
	await process_frame
	thud.show_chapter_end({
		"line": StoryChapters.at(StoryChapters.count() - 1)["won"],
		"seconds": 215.0,
		"seen": 0,
		"grade": "A",
		"next": "",
		"achievements": ["Fumes and Prayers", "Sideways Rain Certified", "Captain's Log Complete"],
	})
	for f in 3: await process_frame
	look("(320, 160) end 8 multi-ach overflow", root, root.get_visible_rect().size)
	var end_sc := thud.find_children("*", "ScrollContainer", true, false)
	check(end_sc.size() == 1 and (end_sc[0] as ScrollContainer).scroll_vertical == 0, "(320, 160) compact summary starts at top of quote")
	thud.free()
	await process_frame
	up.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_screens.cfg"))
	print("screen_tests: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(0 if _failed == 0 else 1)
