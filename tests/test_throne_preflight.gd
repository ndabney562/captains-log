extends SceneTree
## Verifies the interactive pre-flight bathroom sequence and clear bathroom reason per chapter.

var _failed := 0

func check(ok: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", label])
	if not ok: _failed += 1

func _initialize() -> void:
	create_timer(20.0, true).timeout.connect(quit.bind(1))
	await process_frame

	for i in StoryChapters.count():
		var ch := StoryChapters.at(i)
		var cause := str(ch.get("cause", "")).strip_edges()
		check(not cause.is_empty(), "%s: has a non-empty bathroom cause" % ch["title"])

	var t := ThroneRoomController.new()
	root.add_child(t)
	await process_frame

	var braced_count := [0]
	t.braced.connect(func() -> void: braced_count[0] += 1)

	t.start_chapter(0)
	t.is_active = true
	t.strain_pct = 55.0
	t.composure_pct = 80.0
	check(t.brace_ready(), "brace is ready at chapter start")
	check(t.brace(), "brace succeeds when active and off cooldown")
	check(braced_count[0] == 1, "brace emits braced signal")
	check(t.strain_pct < 30.0 and t.composure_pct == 84.0, "brace drops strain and restores composure")
	check(not t.brace_ready() and not t.brace(), "brace respects cooldown")
	t._process(ThroneRoomController.BRACE_COOLDOWN + 0.05)
	check(t.brace_ready(), "brace becomes ready again after cooldown")

	t.door_knock_active = true
	check(not t.brace_ready() and not t.brace(), "brace is unavailable during a door knock")
	t.door_knock_active = false

	t.start_chapter(0)
	t.is_active = true
	t.relief_pct = 20.0
	t._process(0.016)
	check(t.text_alert_active, "pushing past 16% relief triggers an early interactive text before the first errand")
	check(not str(t.text["body"]).contains("drone"), "chapter 1 preflight text does not mention a flying drone")
	t.relief_pct = 46.0
	t._process(0.016)
	check(not t.waiting_for_supply and t.text_alert_active, "errand waits while the preflight text choice is open")
	var susp_before := t.inlaw_suspicion_pct
	t.inlaw_suspicion_pct = 20.0
	t.send_reply(0)
	check(not t.text_alert_active and t.inlaw_suspicion_pct < 20.0, "answering the early text clears it and lowers suspicion (was %.1f)" % susp_before)
	t._process(0.016)
	check(t.waiting_for_supply, "errand triggers once the preflight text is answered")
	t.on_supply_delivered(false)
	t.relief_pct = 18.0
	t._process(0.016)
	check(not t.text_alert_active, "timed/answered preflight text does not immediately re-trigger")

	t.start_chapter(0)
	t.is_active = true
	var won := [false]
	t.session_completed.connect(func() -> void: won[0] = true)
	t.set_pushing(true)
	for step in 500:
		t._process(0.016)
		if t.waiting_for_supply:
			break
	check(not won[0] and t.relief_pct <= 45.0, "continuous push never skips the first errand or completes the chapter early")

	t.free()
	print("throne_preflight_tests: ", "PASS" if _failed == 0 else "FAIL (%d)" % _failed)
	quit(0 if _failed == 0 else 1)
