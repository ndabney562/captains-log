extends SceneTree

func _init() -> void:
	var passed := 0
	var failed := 0
	var tmp_save := "user://test_upgrade_manager_isolated.cfg"
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))

	var u := UpgradeManager.new()
	u.save_path = tmp_save

	if u.CATALOG.size() == 4:
		print("  ok   CATALOG has 4 hardware upgrades")
		passed += 1
	else:
		print("  FAIL CATALOG expected 4 upgrades, got %d" % u.CATALOG.size())
		failed += 1

	for item in u.CATALOG:
		var id := str(item.get("id", ""))
		var cost := int(item.get("cost", 0))
		if id != "" and cost > 0 and not u.has_upgrade(id):
			print("  ok   upgrade %s starts locked with cost %d" % [id, cost])
			passed += 1
		else:
			print("  FAIL upgrade %s initial state invalid" % id)
			failed += 1

	var too_low := u.try_purchase(0, 100)
	if not bool(too_low.get("ok", true)):
		print("  ok   try_purchase rejects insufficient score")
		passed += 1
	else:
		print("  FAIL try_purchase should reject score < cost")
		failed += 1

	var oob := u.try_purchase(-1, 9999)
	if not bool(oob.get("ok", true)):
		print("  ok   try_purchase rejects out-of-bounds index")
		passed += 1
	else:
		print("  FAIL try_purchase should reject negative index")
		failed += 1

	var ok_buy := u.try_purchase(0, 600)
	if bool(ok_buy.get("ok", false)) and u.has_upgrade("lipo_6s"):
		print("  ok   try_purchase installs lipo_6s when score >= 500")
		passed += 1
	else:
		print("  FAIL try_purchase failed to install lipo_6s")
		failed += 1

	var dup := u.try_purchase(0, 9999)
	if not bool(dup.get("ok", true)):
		print("  ok   try_purchase rejects duplicate install")
		passed += 1
	else:
		print("  FAIL try_purchase should reject already-installed upgrade")
		failed += 1

	# Story chapter completion, best grade retention, and free upgrade picks
	u.finish_chapter(0, "B")
	u.finish_chapter(0, "A")
	u.finish_chapter(0, "C")
	if u.chapters_done == 1 and u.picks_owed == 1 and u.pick_waiting() and str(u.grades.get(0, "")) == "A":
		print("  ok   finish_chapter grants 1 pick on first clear and keeps best grade")
		passed += 1
	else:
		print("  FAIL finish_chapter state unexpected (done=%d picks=%d grade=%s)" % [u.chapters_done, u.picks_owed, str(u.grades.get(0, ""))])
		failed += 1

	if u.grant(1) and u.has_upgrade("waterproof") and u.picks_owed == 0 and not u.pick_waiting():
		print("  ok   grant unlocks waterproof and decrements picks_owed")
		passed += 1
	else:
		print("  FAIL grant did not unlock waterproof cleanly")
		failed += 1

	# Delivery & Rush records + save/load round-trip
	var is_rec1 := u.record_delivery(1200, 3, 14.5)
	var is_rec2 := u.record_delivery(1800, 4, 18.0)
	var is_rush_best := u.record_rush_finish(2650, 6)
	u.last_excuse_line = "Told them it was the brisket."
	u.save_stats()

	var u2 := UpgradeManager.new()
	u2.save_path = tmp_save
	u2.load_stats()
	if is_rec1 and not is_rec2 and is_rush_best and u2.best_score == 1800 and u2.best_streak == 4 and is_equal_approx(u2.fastest_run_sec, 14.5) and u2.best_rush_score == 2650 and u2.best_rush_deliveries == 6 and u2.has_upgrade("lipo_6s") and u2.has_upgrade("waterproof") and u2.last_excuse_line == "Told them it was the brisket.":
		print("  ok   save_stats/load_stats round-trips upgrades, records, and story state")
		passed += 1
	else:
		print("  FAIL save_stats/load_stats round-trip mismatch")
		failed += 1

	u.free()
	u2.free()
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))

	if failed > 0:
		print("upgrade_manager_tests: FAIL (%d failed)" % failed)
		quit(1)
	else:
		print("upgrade_manager_tests: PASS (%d passed)" % passed)
		quit(0)
