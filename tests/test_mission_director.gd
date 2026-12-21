extends SceneTree
## Headless contract tests for MissionDirector supply quotes, panic tiers, and signals.
const MissionDirectorScript := preload("res://scripts/mission_director.gd")

var fails := 0

func ok(cond: bool, msg: String) -> void:
	if cond:
		print("  ok   ", msg)
	else:
		print("  FAIL ", msg)
		fails += 1

func _init() -> void:
	var req: Dictionary = MissionDirectorScript.REQUEST_QUOTES
	for item_id in ["tp", "plunger", "phone", "spray", "coffee"]:
		ok(req.has(item_id) and (req[item_id] as Array).size() >= 2,
			"REQUEST_QUOTES has >= 2 lines for %s" % item_id)

	ok(MissionDirectorScript.PANIC_45_QUOTES.size() >= 2, "PANIC_45_QUOTES populated")
	ok(MissionDirectorScript.PANIC_75_QUOTES.size() >= 2, "PANIC_75_QUOTES populated")
	ok(MissionDirectorScript.PANIC_90_QUOTES.size() >= 2, "PANIC_90_QUOTES populated")
	ok(MissionDirectorScript.STUNT_REACT_QUOTES.size() >= 2, "STUNT_REACT_QUOTES populated")
	ok(MissionDirectorScript.MUD_RUIN_QUOTES.size() >= 1, "MUD_RUIN_QUOTES populated")

	var md: Node = MissionDirectorScript.new()
	for sig_name in ["hud_updated", "toast_requested", "stunt_triggered", "rush_completed", "captain_log_completed"]:
		ok(md.has_signal(sig_name), "MissionDirector exposes signal %s" % sig_name)
	md.free()

	print("mission_director_tests: ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(0 if fails == 0 else 1)
