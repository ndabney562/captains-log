extends SceneTree

func _init() -> void:
	var passed := 0
	var failed := 0
	var u := UpgradeManager.new()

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

	u.free()
	if failed > 0:
		print("upgrade_manager_tests: FAIL (%d failed)" % failed)
		quit(1)
	else:
		print("upgrade_manager_tests: PASS (%d passed)" % passed)
		quit(0)
