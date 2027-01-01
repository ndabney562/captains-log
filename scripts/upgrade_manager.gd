extends Node
class_name UpgradeManager

## Phase 4A: Porch Upgrade Bench & Persistent Stats (user://save_stats.cfg)
## Manages 4 hardware upgrades purchased with earned delivery points:
##   1. lipo_6s       (500 pts) — Flies longer, and a bit faster/climb
##   2. waterproof    (650 pts) — Shields water-sensitive cargo from rainstorms
##   3. gyro_winch    (800 pts) — Cuts pendulum sway in half & prevents coffee spills
##   4. crossfire_rx  (450 pts) — Eliminates corrugated metal shed RF static

signal upgrades_changed(unlocked: Dictionary)

const SAVE_PATH := "user://save_stats.cfg"

const CATALOG := [
	{
		"id": "lipo_6s",
		"key": "1",
		"name": "Bigger battery",
		"cost": 500,
		"desc": "Flies longer, and a bit faster"
	},
	{
		"id": "waterproof",
		"key": "2",
		"name": "Rain cover",
		"cost": 650,
		"desc": "Paper and phone stay dry"
	},
	{
		"id": "gyro_winch",
		"key": "3",
		"name": "Steady cable",
		"cost": 800,
		"desc": "Swings less and never spills coffee"
	},
	{
		"id": "crossfire_rx",
		"key": "4",
		"name": "Stronger signal",
		"cost": 450,
		"desc": "Clear picture behind the shed"
	}
]

var unlocked: Dictionary = {
	"lipo_6s": false,
	"waterproof": false,
	"gyro_winch": false,
	"crossfire_rx": false
}

var best_score: int = 0
var best_streak: int = 1
var total_deliveries: int = 0
var fastest_run_sec: float = 999.0
var best_rush_score: int = 0
var best_rush_deliveries: int = 0
var mouse_sens_mult: float = 1.0
var base_fov: float = 88.0
var master_vol: float = 0.85

## Chapters finished in a row from the first; the next one is open.
var chapters_done: int = 0
var grades: Dictionary = {}
var achievements: Dictionary = {}
var won_chapter_ids: Array[String] = []
var texts_answered: int = 0
## Free upgrades earned by finishing chapters and not chosen yet.
var picks_owed: int = 0
## What the last excuse you texted turned into, for the next log page.
var last_excuse_line: String = ""
var save_path: String = SAVE_PATH

func _ready() -> void:
	load_stats()

## One free upgrade for each chapter but the last, the first time it is finished.
func finish_chapter(i: int, grade: String) -> void:
	if i >= chapters_done and i < StoryChapters.count() - 1 and not all_unlocked(): picks_owed += 1
	chapters_done = maxi(chapters_done, i + 1)
	if not grades.has(i) or grade < str(grades[i]):  # "A" sorts before "B"
		grades[i] = grade
	var ch_id := str(StoryChapters.at(i).get("id", ""))
	if not ch_id.is_empty() and not won_chapter_ids.has(ch_id):
		won_chapter_ids.append(ch_id)
	save_stats()


func record_achievements(stats: Dictionary) -> Array[String]:
	var earned := StoryChapters.evaluate_achievements(stats)
	var newly_unlocked: Array[String] = []
	for ach_id in earned:
		if not bool(achievements.get(ach_id, false)):
			achievements[ach_id] = true
			newly_unlocked.append(ach_id)
	if not newly_unlocked.is_empty():
		save_stats()
	return newly_unlocked

## Picked between chapters, free of charge.
func grant(index: int) -> bool:
	if index < 0 or index >= CATALOG.size() or has_upgrade(CATALOG[index]["id"]):
		return false
	unlocked[CATALOG[index]["id"]] = true
	picks_owed = maxi(0, picks_owed - 1)
	save_stats()
	upgrades_changed.emit(unlocked)
	return true

func all_unlocked() -> bool:
	return not unlocked.values().has(false)

func pick_waiting() -> bool:
	return picks_owed > 0 and not all_unlocked()

func has_upgrade(id: String) -> bool:
	return bool(unlocked.get(id, false))

func try_purchase(index: int, available_score: int) -> Dictionary:
	if index < 0 or index >= CATALOG.size():
		return {"ok": false, "msg": ""}
	var item: Dictionary = CATALOG[index]
	var id: String = item["id"]
	var cost: int = int(item["cost"])
	if has_upgrade(id):
		return {"ok": false, "msg": "%s already installed!" % item["name"]}
	if available_score < cost:
		return {"ok": false, "msg": "Need %d pts for %s (have %d)." % [cost, item["name"], available_score]}
	unlocked[id] = true
	save_stats()
	upgrades_changed.emit(unlocked)
	return {"ok": true, "cost": cost, "name": item["name"], "msg": "INSTALLED: %s!" % item["name"].to_upper()}

func record_delivery(current_score: int, current_streak: int, run_sec: float = 999.0) -> bool:
	total_deliveries += 1
	best_score = maxi(best_score, current_score)
	best_streak = maxi(best_streak, current_streak)
	var is_record: bool = false
	if run_sec > 0.5 and run_sec < fastest_run_sec:
		fastest_run_sec = run_sec
		is_record = true
	save_stats()
	return is_record

func record_rush_finish(rush_score: int, rush_deliv: int) -> bool:
	var is_new_best: bool = rush_score > best_rush_score
	best_rush_score = maxi(best_rush_score, rush_score)
	best_rush_deliveries = maxi(best_rush_deliveries, rush_deliv)
	save_stats()
	return is_new_best

func save_stats() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_score", best_score)
	cfg.set_value("stats", "best_streak", best_streak)
	cfg.set_value("stats", "total_deliveries", total_deliveries)
	cfg.set_value("stats", "fastest_run_sec", fastest_run_sec)
	cfg.set_value("stats", "best_rush_score", best_rush_score)
	cfg.set_value("stats", "best_rush_deliveries", best_rush_deliveries)
	cfg.set_value("settings", "mouse_sens_mult", mouse_sens_mult)
	cfg.set_value("settings", "base_fov", base_fov)
	cfg.set_value("settings", "master_vol", master_vol)
	cfg.set_value("story", "chapters_done", chapters_done)
	cfg.set_value("story", "grades", grades)
	cfg.set_value("story", "achievements", achievements)
	cfg.set_value("story", "won_chapter_ids", won_chapter_ids)
	cfg.set_value("story", "texts_answered", texts_answered)
	cfg.set_value("story", "picks_owed", picks_owed)
	cfg.set_value("story", "last_excuse_line", last_excuse_line)
	for k in unlocked.keys():
		cfg.set_value("upgrades", k, unlocked[k])
	cfg.save(save_path)

func load_stats() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(save_path) != OK:
		return
	best_score = int(cfg.get_value("stats", "best_score", 0))
	best_streak = int(cfg.get_value("stats", "best_streak", 1))
	total_deliveries = int(cfg.get_value("stats", "total_deliveries", 0))
	fastest_run_sec = float(cfg.get_value("stats", "fastest_run_sec", 999.0))
	best_rush_score = int(cfg.get_value("stats", "best_rush_score", 0))
	best_rush_deliveries = int(cfg.get_value("stats", "best_rush_deliveries", 0))
	mouse_sens_mult = float(cfg.get_value("settings", "mouse_sens_mult", 1.0))
	base_fov = float(cfg.get_value("settings", "base_fov", 88.0))
	master_vol = float(cfg.get_value("settings", "master_vol", 0.85))
	chapters_done = clampi(int(cfg.get_value("story", "chapters_done", 0)), 0, StoryChapters.count())
	var saved_grades: Variant = cfg.get_value("story", "grades", {})
	grades = saved_grades if saved_grades is Dictionary else {}
	var saved_ach: Variant = cfg.get_value("story", "achievements", {})
	achievements = saved_ach if saved_ach is Dictionary else {}
	var saved_won: Variant = cfg.get_value("story", "won_chapter_ids", [])
	won_chapter_ids.clear()
	if saved_won is Array:
		for wid in saved_won:
			var s := str(wid)
			if not s.is_empty() and not won_chapter_ids.has(s):
				won_chapter_ids.append(s)
	# Seed won_chapter_ids from legacy chapters_done / grades so older saves keep campaign credit.
	for i in range(chapters_done):
		var cid := str(StoryChapters.at(i).get("id", ""))
		if not cid.is_empty() and not won_chapter_ids.has(cid):
			won_chapter_ids.append(cid)
	for g_key in grades.keys():
		var gi := int(g_key)
		if gi >= 0 and gi < StoryChapters.count():
			var cid := str(StoryChapters.at(gi).get("id", ""))
			if not cid.is_empty() and not won_chapter_ids.has(cid):
				won_chapter_ids.append(cid)
	texts_answered = maxi(0, int(cfg.get_value("story", "texts_answered", 0)))
	last_excuse_line = str(cfg.get_value("story", "last_excuse_line", ""))
	for k in unlocked.keys():
		unlocked[k] = bool(cfg.get_value("upgrades", k, false))
	# Saves from before picks were kept: whatever is missing was lost by closing the game too early.
	var owned_count := unlocked.values().count(true)
	var missing := mini(chapters_done, mini(StoryChapters.count() - 1, CATALOG.size())) - owned_count
	picks_owed = clampi(int(cfg.get_value("story", "picks_owed", missing)), 0, CATALOG.size() - owned_count)
