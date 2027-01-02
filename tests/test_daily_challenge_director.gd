extends SceneTree
## Headless unit test suite for DailyChallengeDirector (GQ-2027-01-01-21).
## Zero 3D rendering dependencies; runs via: godot --headless --script tests/test_daily_challenge_director.gd

const DailyDirectorScript := preload("res://scripts/daily_challenge_director.gd")
const BigDaveScript := preload("res://scripts/big_dave.gd")
const MissionDirectorScript := preload("res://scripts/mission_director.gd")
const ThroneScript := preload("res://scripts/throne_room_controller.gd")
const DroneScript := preload("res://scripts/drone_controller.gd")
const WorldScript := preload("res://scripts/homestead_world_builder.gd")

class MockWorld extends WorldScript:
	var _mock_dave: BigDave
	func get_dave() -> BigDave:
		return _mock_dave

var passed := 0
var failed := 0


func ok(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
		passed += 1
	else:
		print("  FAIL ", msg)
		failed += 1


func _iso_for_day_offset(base_day_index: int) -> String:
	# Generates valid consecutive YYYY-MM-DD dates across Jan/Feb/Mar 2027.
	var month_days := [31, 28, 31, 30]
	var rem := base_day_index
	for m_idx in month_days.size():
		if rem < month_days[m_idx]:
			return "2027-%02d-%02d" % [m_idx + 1, rem + 1]
		rem -= month_days[m_idx]
	return "2027-05-01"


func _init() -> void:
	var tmp_save := "user://test_daily_yard_save_isolated.json"
	var global_tmp := ProjectSettings.globalize_path(tmp_save)
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(global_tmp)

	# TC-01: Deterministic YYYY-MM-DD Seed & Deck Reproducibility
	var d1 = DailyDirectorScript.new(tmp_save)
	var d2 = DailyDirectorScript.new(tmp_save)
	var c1: Dictionary = d1.build_daily_challenge("2027-01-01")
	var c2: Dictionary = d2.build_daily_challenge("2027-01-01")
	ok(not c1.is_empty() and int(c1["seed"]) != 0, "TC-01: valid date produces non-zero deterministic seed")
	ok(int(c1["seed"]) == int(c2["seed"]), "TC-01: identical seed across fresh instances")
	ok(c1["modifier_ids"] == c2["modifier_ids"], "TC-01: identical ordered 3-card modifier_ids across instances")
	ok(is_equal_approx(float(c1["score_mult"]), float(c2["score_mult"])), "TC-01: identical score_mult across instances")
	ok(d1.build_daily_challenge("2027-02-29").is_empty(), "TC-01: rejects invalid calendar date 2027-02-29")
	ok(d1.build_daily_challenge("not-a-date").is_empty(), "TC-01: rejects malformed date string")
	ok(d1.build_daily_challenge("2027-+1-+5").is_empty(), "TC-01: rejects leading '+' sign in ISO date")

	# TC-02: Distinct Dates & Zero Conflict Violations across 30 consecutive dates
	var all_valid := true
	var unique_decks := {}
	for day in range(1, 31):
		var iso := "2027-01-%02d" % day
		var ch: Dictionary = d1.build_daily_challenge(iso)
		var ids: Array = ch.get("modifier_ids", [])
		var cards: Array = ch.get("cards", [])
		if ids.size() != 3 or cards.size() != 3:
			all_valid = false
			break
		if str(cards[0]["category"]) != "hazard" or str(cards[1]["category"]) != "stealth" or str(cards[2]["category"]) != "scoring":
			all_valid = false
			break
		if ids[0] == ids[1] or ids[1] == ids[2] or ids[0] == ids[2]:
			all_valid = false
			break
		for i in range(3):
			var conflicts: Array = cards[i].get("conflicts_with", [])
			for j in range(3):
				if i != j and conflicts.has(ids[j]):
					all_valid = false
		unique_decks[",".join(ids)] = true
	ok(all_valid, "TC-02: all 30 consecutive dates have 1 hazard, 1 stealth, 1 scoring, 0 duplicates, 0 conflicts")
	ok(unique_decks.size() > 1, "TC-02: distinct dates produce varied daily decks (%d unique)" % unique_decks.size())

	# TC-03: Modifier Parameter Aggregation & Clamp Safety
	var agg: Dictionary = d1.aggregate_modifiers(["gust_alley", "eagle_eye_dave", "moon_only_purist"])
	ok(is_equal_approx(float(agg["wind_mult"]), 1.65), "TC-03: gust_alley wind_mult == 1.65")
	ok(is_equal_approx(float(agg["dave_sight_m"]), 20.0), "TC-03: eagle_eye_dave dave_sight_m == 20.0")
	ok(is_equal_approx(float(agg["dave_sight_half_deg"]), 68.0), "TC-03: eagle_eye_dave dave_sight_half_deg == 68.0")
	ok(is_equal_approx(float(agg["moon_points_mult"]), 3.0), "TC-03: moon_only_purist moon_points_mult == 3.0")
	ok(is_equal_approx(float(agg["daily_score_mult"]), 1.85), "TC-03: combined daily_score_mult == 1.85 (within [0.75, 2.50])")

	# Verify BigDave optional multiplier wiring without 3D scene rendering
	var dave = BigDaveScript.new()
	dave.apply_challenge_params(agg)
	ok(is_equal_approx(BigDaveScript.SIGHT_M * dave.sight_range_mult, 20.0), "TC-03b: BigDave sight_range_mult wires to 20.0m")
	ok(is_equal_approx(BigDaveScript.SIGHT_HALF_DEG * dave.sight_angle_mult, 68.0), "TC-03b: BigDave sight_angle_mult wires to 68.0 deg")
	dave.reset_challenge_params()
	ok(is_equal_approx(dave.sight_range_mult, 1.0) and is_equal_approx(dave.speed_mult, 1.0), "TC-03b: BigDave reset_challenge_params restores defaults")
	dave.free()

	# TC-04: Double-Drop Combo Window & Streak Cap
	var dd_params: Dictionary = d1.aggregate_modifiers(["double_drop_combo"])
	var deliv2: Dictionary = DailyDirectorScript.evaluate_delivery_scoring(dd_params, 500, false, 7, 18.0, 0, 0)
	var deliv3: Dictionary = DailyDirectorScript.evaluate_delivery_scoring(dd_params, 500, false, 8, 27.0, 0, 0)
	ok(is_equal_approx(float(deliv2["combo_mult"]), 2.0), "TC-04: delivery 2 at 18.0s <= 22.0s earns 2.0x combo_mult")
	ok(int(deliv2["next_streak"]) == 8 and int(deliv2["max_streak"]) == 8, "TC-04: streak scales up to 8 under double_drop_combo")
	ok(is_equal_approx(float(deliv3["combo_mult"]), 1.0), "TC-04: delivery 3 at 27.0s > 22.0s earns 1.0x combo_mult")

	# TC-05: Zero-Sighting Stealth Bonus (ghost_delivery)
	var ghost_params: Dictionary = d1.aggregate_modifiers(["ghost_delivery"])
	var ghost_clean: Dictionary = DailyDirectorScript.evaluate_delivery_scoring(ghost_params, 400, false, 1, -1.0, 0, 0)
	var ghost_seen: Dictionary = DailyDirectorScript.evaluate_delivery_scoring(ghost_params, 400, false, 1, -1.0, 1, 0)
	ok(int(ghost_clean["ghost_bonus_points"]) == 400 and is_equal_approx(float(ghost_clean["ghost_bonus_time_s"]), 3.0),
		"TC-05: sightings_in_leg == 0 awards +400 points and +3.0s")
	ok(int(ghost_seen["ghost_bonus_points"]) == 0 and is_equal_approx(float(ghost_seen["ghost_bonus_time_s"]), 0.0),
		"TC-05: sightings_in_leg == 1 awards 0 bonus points and 0.0s")

	# TC-06: Endless Wave Escalation & Time Bonus Floor
	var w11: Dictionary = DailyDirectorScript.endless_wave_params(30, false)
	ok(int(w11["wave"]) == 11, "TC-06: 30 deliveries -> wave 11")
	ok(is_equal_approx(float(w11["wind_scale"]), 2.2), "TC-06: wave 11 wind_scale == 2.2")
	ok(is_equal_approx(float(w11["panic_rate_scale"]), 2.0), "TC-06: wave 11 panic_rate_scale == 2.0")
	ok(is_equal_approx(float(w11["delivery_time_bonus"]), 4.0), "TC-06: wave 11 standard delivery_time_bonus floors at 4.0s")

	# TC-07: Calendar Streak Rollover, Same-Day Idempotency & Gap Reset
	var s1: Dictionary = d1.record_daily_run("2027-01-01", 1200, 3)
	ok(int(s1["daily"]["current_daily_streak"]) == 1, "TC-07: clear 2027-01-01 sets current_daily_streak = 1")
	var s2: Dictionary = d1.record_daily_run("2027-01-01", 2400, 5)
	var rec01: Dictionary = s2["daily"]["history"]["2027-01-01"]
	ok(int(s2["daily"]["current_daily_streak"]) == 1 and int(rec01["first_attempt_score"]) == 1200 and int(rec01["best_score"]) == 2400,
		"TC-07: same-day replay keeps streak=1, preserves first_attempt_score=1200, updates best_score=2400")
	var s3: Dictionary = d1.record_daily_run("2027-01-02", 1800, 4)
	ok(int(s3["daily"]["current_daily_streak"]) == 2 and int(s3["daily"]["best_daily_streak"]) == 2,
		"TC-07: consecutive day 2027-01-02 increments streak to 2")
	var s4: Dictionary = d1.record_daily_run("2027-01-04", 1500, 3)
	ok(int(s4["daily"]["current_daily_streak"]) == 1 and int(s4["daily"]["best_daily_streak"]) == 2,
		"TC-07: gap to 2027-01-04 resets current_daily_streak=1 while keeping best_daily_streak=2")
	var s5: Dictionary = d1.record_daily_run("2027-01-05", 1600, 3)
	var s_hist: Dictionary = d1.record_daily_run("2027-01-03", 1900, 4)
	ok(int(s5["daily"]["current_daily_streak"]) == 2 and int(s_hist["daily"]["current_daily_streak"]) == 2 and str(s_hist["daily"]["last_clear_date"]) == "2027-01-05",
		"TC-07b: clearing older historical date does not clobber newer active streak or last_clear_date")

	# TC-09: MissionDirector Daily Challenge sighting + porch sweep integration (P1 regression guard)
	var md = MissionDirectorScript.new()
	var mock_world := MockWorld.new()
	var mock_dave = BigDaveScript.new()
	mock_world._mock_dave = mock_dave
	var mock_drone = DroneScript.new()
	var mock_throne = ThroneScript.new()
	mock_throne.chapter = {"dave_watches": false}
	mock_dave.position = Vector3(0.0, 0.0, 0.0)
	mock_dave.rotation.y = 0.0
	mock_drone.position = Vector3(0.0, 4.0, 8.0) # directly in front of BigDave (sin 0, cos 0 = +Z) above HIDDEN_BELOW_M
	md.world = mock_world
	md.drone = mock_drone
	md.throne = mock_throne
	md.is_story_mode = false
	md.is_rush_mode = true
	md.is_daily_challenge = true
	md.active_challenge_params = d1.aggregate_modifiers(["porch_sweep_fast", "ghost_delivery"])
	md._unseen_for = 10.0
	md._sightings_in_leg = 0
	md.panic_pct = 10.0
	md._step_sighting(0.5)
	ok(md._sightings_in_leg == 1, "TC-09: Daily Challenge _step_sighting increments _sightings_in_leg when Dave sees drone")
	ok(mock_throne.times_seen == 0, "TC-09: Daily Challenge sighting does not mutate story throne.times_seen")
	ok(md.panic_pct > 10.0, "TC-09: Daily Challenge sighting adds panic_pct")
	var panic_before_sweep: float = md.panic_pct
	md._porch_sweep_angle_deg = 0.0
	mock_drone.position = Vector3(0.0, 4.0, -10.0) # directly along -Z beam from porch (0, -3.5)
	md._step_porch_sweep(0.1)
	ok(md._porch_sweep_angle_deg > 0.0 and md.panic_pct > panic_before_sweep,
		"TC-09: porch_sweep_fast steps beam angle and adds panic when drone enters sweep cone")
	md.free()
	mock_world.free()
	mock_dave.free()
	mock_drone.free()
	mock_throne.free()

	# TC-08: Save/Load Round-Trip, 60-Day Pruning & Corrupt JSON Fallback
	d1.record_endless_run(9850, 14, 7, 5)
	var big_data: Dictionary = d1.load_save()
	for i in range(65):
		var iso := _iso_for_day_offset(i)
		big_data["daily"]["history"][iso] = {
			"seed": 12345 + i,
			"modifier_ids": ["gust_alley", "eagle_eye_dave", "ghost_delivery"],
			"score_mult": 1.75,
			"first_attempt_score": 1000 + i,
			"best_score": 1000 + i,
			"best_deliveries": 3,
			"cleared": true,
			"attempts": 1,
		}
	d1.save_data(big_data)
	var reloaded: Dictionary = d2.load_save()
	var hist: Dictionary = reloaded["daily"]["history"]
	ok(hist.size() == 60, "TC-08: 65 dates pruned to 60 newest dates on save/reload (got %d)" % hist.size())
	ok(not hist.has("2027-01-01") and hist.has(_iso_for_day_offset(64)), "TC-08: oldest dates dropped and newest date retained")
	ok(int(reloaded["endless"]["best_score"]) == 9850, "TC-08: endless.best_score intact after round-trip")

	var corrupt_f := FileAccess.open(tmp_save, FileAccess.WRITE)
	corrupt_f.store_string("{not valid json!!!")
	corrupt_f.close()
	var fallback: Dictionary = d2.load_save()
	ok(int(fallback["schema_version"]) == 1 and int(fallback["endless"]["best_score"]) == 0 and (fallback["daily"]["history"] as Dictionary).is_empty(),
		"TC-08: corrupt JSON falls back cleanly to default state with zero errors")

	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(global_tmp)

	# TC-10: FPVHud Daily/Endless launch buttons, Again -> retry_chosen fix, and challenge HUD summary
	var hud: FPVHud = load("res://scenes/fpv_hud.tscn").instantiate()
	root.add_child(hud)
	await process_frame
	var got := {"daily": 0, "endless": 0, "retry": 0, "rush": 0}
	hud.daily_chosen.connect(func() -> void: got["daily"] += 1)
	hud.endless_chosen.connect(func() -> void: got["endless"] += 1)
	hud.retry_chosen.connect(func() -> void: got["retry"] += 1)
	hud.rush_chosen.connect(func() -> void: got["rush"] += 1)

	hud.show_title(0)
	await process_frame
	hud._page_opened_ms = Time.get_ticks_msec() - 1000
	var daily_btn := hud._page.find_child("DailyButton", true, false) as Button
	var endless_btn := hud._page.find_child("EndlessButton", true, false) as Button
	ok(daily_btn != null and endless_btn != null, "TC-10: title screen exposes DailyButton and EndlessButton")
	if daily_btn != null:
		daily_btn.pressed.emit()
	if endless_btn != null:
		endless_btn.pressed.emit()
	ok(got["daily"] == 1 and got["endless"] == 1, "TC-10: DailyButton/EndlessButton emit daily_chosen and endless_chosen")

	hud.show_rush_end({
		"score": 4200, "deliveries": 4, "bullseyes": 1, "is_new_best": true, "best_score": 4200,
		"mode": "daily", "daily_streak": 3, "modifiers": ["Gust Alley", "Eagle-Eye Dave", "Ghost Delivery"],
	})
	await process_frame
	hud._page_opened_ms = Time.get_ticks_msec() - 1000
	var again_btn := hud._page.find_child("AgainButton", true, false) as Button
	ok(again_btn != null, "TC-10: show_rush_end exposes AgainButton")
	if again_btn != null:
		again_btn.pressed.emit()
	ok(got["retry"] == 1 and got["rush"] == 0, "TC-10: show_rush_end Again emits retry_chosen (not rush_chosen)")

	hud.close_page()
	hud.update_telemetry({"phase": "flying", "rush": true, "goal": "Get the *tp*.", "tip": "400 points", "challenge_summary": "Daily · ×1.75\nGust Alley · Eagle-Eye Dave"})
	ok(hud._challenge_label.visible and hud._challenge_label.text.contains("Gust Alley"), "TC-10: flying HUD displays active challenge_summary")
	hud.update_telemetry({"phase": "flying", "rush": false, "goal": "Get the *tp*.", "tip": "Follow the trail.", "challenge_summary": ""})
	ok(not hud._challenge_label.visible, "TC-10: flying HUD hides challenge_summary when empty")
	hud.free()
	await process_frame

	# TC-10b: MissionDirector._challenge_hud_summary uses human-readable card titles (not raw snake_case IDs)
	var md_hud := MissionDirector.new()
	md_hud.daily_director = d1
	var daily_built := d1.build_daily_challenge("2027-01-01")
	md_hud.is_daily_challenge = true
	md_hud.active_daily_date = "2027-01-01"
	md_hud.active_challenge_params = daily_built["params"]
	md_hud.active_daily_cards.clear()
	for c in daily_built["cards"]:
		md_hud.active_daily_cards.append(c)
	var summary_txt := md_hud._challenge_hud_summary()
	var first_card: Dictionary = daily_built["cards"][0]
	var first_title := str(first_card.get("title", ""))
	var first_id := str(first_card.get("id", ""))
	ok(first_title != "" and summary_txt.contains(first_title) and not summary_txt.contains(first_id),
		"TC-10b: _challenge_hud_summary renders human-readable card title '%s' (not raw id '%s')" % [first_title, first_id])
	md_hud.free()

	# TC-10c: Expired daily streak reports 0 when a calendar day was missed before a failed run
	var streak_save := {"current_daily_streak": 2, "last_clear_date": "2027-01-02"}
	ok(DailyChallengeDirector.active_daily_streak(streak_save, "2027-01-02") == 2, "TC-10c: same-day streak stays 2")
	ok(DailyChallengeDirector.active_daily_streak(streak_save, "2027-01-03") == 2, "TC-10c: consecutive-day streak stays 2")
	ok(DailyChallengeDirector.active_daily_streak(streak_save, "2027-01-04") == 0, "TC-10c: missed day expires displayed streak to 0")

	print("daily_challenge_director_tests: ", "PASS (%d passed)" % passed if failed == 0 else "FAIL (%d failed, %d passed)" % [failed, passed])
	quit(0 if failed == 0 else 1)
