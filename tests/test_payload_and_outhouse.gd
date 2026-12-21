extends SceneTree

func _init() -> void:
	var passed := 0
	var failed := 0

	# 1. PayloadItem attach / release / respawn state transitions
	var item := PayloadItem.new()
	item.item_id = "coffee"
	item.display_name = "Hot Coffee"
	item.is_spillable = true
	item.is_water_sensitive = true
	item.is_fragile = true

	var ruined_reasons: Array[String] = []
	item.ruined.connect(func(_it: PayloadItem, reason: String) -> void:
		ruined_reasons.append(reason)
	)

	item.attach_to_drone()
	if item.is_carried and not item.is_on_table and item.freeze and item.collision_layer == 0:
		print("  ok   attach_to_drone sets carried & disables collision")
		passed += 1
	else:
		print("  FAIL attach_to_drone state invalid")
		failed += 1

	item.release_with_velocity(Vector3(1.5, -0.5, 0.0))
	if not item.is_carried and not item.is_on_table and not item.freeze and item.collision_layer == 2:
		print("  ok   release_with_velocity unfreezes & restores collision")
		passed += 1
	else:
		print("  FAIL release_with_velocity state invalid")
		failed += 1

	# 2. Spillable coffee bank ruin + auto-respawn
	item.attach_to_drone()
	for _i in range(40):
		item.tick_carried(0.25, 45.0, false)
	if ruined_reasons.size() >= 1 and ruined_reasons[0].find("Spilled hot coffee") != -1 and item.is_on_table and item.integrity == 100.0:
		print("  ok   steep bank spills coffee and respawns to table")
		passed += 1
	else:
		print("  FAIL steep bank ruin failed (reasons=%s)" % [str(ruined_reasons)])
		failed += 1

	# 3. Rain soak ruin
	ruined_reasons.clear()
	item.is_spillable = false
	item.attach_to_drone()
	for _i in range(80):
		item.tick_carried(0.5, 0.0, true)
	if ruined_reasons.size() >= 1 and ruined_reasons[0].find("soaked in the rain") != -1 and item.is_on_table:
		print("  ok   rain soaks water-sensitive payload and respawns")
		passed += 1
	else:
		print("  FAIL rain soak ruin failed (reasons=%s)" % [str(ruined_reasons)])
		failed += 1

	# 4. Mud puddle immediate ruin
	ruined_reasons.clear()
	item.attach_to_drone()
	item.ruin_in_mud()
	if ruined_reasons.size() == 1 and ruined_reasons[0].find("mud puddle") != -1 and item.is_on_table and item.integrity == 100.0:
		print("  ok   ruin_in_mud emits signal and respawns")
		passed += 1
	else:
		print("  FAIL ruin_in_mud failed")
		failed += 1

	# 5. OuthouseZone delivery signal (standard vs crescent skill shot) + carried guard
	var zone := OuthouseZone.new()
	var deliveries: Array = []
	zone.payload_delivered.connect(func(delivered_item: PayloadItem, is_skill: bool) -> void:
		deliveries.append({"id": delivered_item.item_id, "skill": is_skill})
	)

	item.attach_to_drone()
	zone._on_drop_entered(item)
	zone._on_crescent_entered(item)
	if deliveries.is_empty():
		print("  ok   OuthouseZone ignores payload while still carried")
		passed += 1
	else:
		print("  FAIL OuthouseZone emitted while payload was carried")
		failed += 1

	item.release_with_velocity(Vector3.ZERO)
	zone._on_drop_entered(item)
	zone._on_crescent_entered(item)
	if deliveries.size() == 2 and not bool(deliveries[0]["skill"]) and bool(deliveries[1]["skill"]):
		print("  ok   OuthouseZone emits standard drop and 2x crescent skill shot")
		passed += 1
	else:
		print("  FAIL OuthouseZone delivery signals invalid: %s" % str(deliveries))
		failed += 1

	zone.flash_delivery_lantern(true)
	if zone._flash_timer == 1.0:
		print("  ok   flash_delivery_lantern arms flash timer")
		passed += 1
	else:
		print("  FAIL flash_delivery_lantern did not arm timer")
		failed += 1

	zone.free()
	item.free()
	if failed > 0:
		print("payload_and_outhouse_tests: FAIL (%d failed)" % failed)
		quit(1)
	else:
		print("payload_and_outhouse_tests: PASS (%d passed)" % passed)
		quit(0)
