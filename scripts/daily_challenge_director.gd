class_name DailyChallengeDirector
extends RefCounted
## Pure GDScript director for deterministic Daily Yard Challenges, Endless Streak wave scaling,
## and versioned local streak/high-score persistence (zero 3D rendering dependencies).

const MODIFIERS_PATH := "res://data/daily_modifiers.json"
const DEFAULT_SAVE_PATH := "user://daily_yard_save.json"
const SCHEMA_VERSION := 1
const MAX_HISTORY_DAYS := 60
const DAILY_CLEAR_DELIVERIES := 3
const SCORE_MULT_MIN := 0.75
const SCORE_MULT_MAX := 2.50
const CATEGORIES: Array[String] = ["hazard", "stealth", "scoring"]

const DEFAULT_DAVE_SPEED := 1.0
const DEFAULT_DAVE_SIGHT_M := 16.0
const DEFAULT_DAVE_SIGHT_HALF_DEG := 55.0
const DEFAULT_DAVE_GRILL_PAUSE := 6.0
const DEFAULT_FORGET_SECONDS := 2.5

# 64-bit FNV-1a constants (signed 64-bit two's-complement representation of 0xcbf29ce484222325)
const _FNV_OFFSET_BASIS := -3750763034362895579
const _FNV_PRIME := 1099511628211

var save_path: String = DEFAULT_SAVE_PATH
var modifiers_path: String = MODIFIERS_PATH
var _cards_cache: Array[Dictionary] = []
var _cards_by_id: Dictionary = {}


func _init(p_save_path: String = DEFAULT_SAVE_PATH, p_modifiers_path: String = MODIFIERS_PATH) -> void:
	save_path = p_save_path
	modifiers_path = p_modifiers_path


func _ensure_catalog() -> void:
	if not _cards_cache.is_empty():
		return
	var f := FileAccess.open(modifiers_path, FileAccess.READ)
	if f == null:
		return
	var raw := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var cards: Variant = (parsed as Dictionary).get("cards", [])
	if typeof(cards) != TYPE_ARRAY:
		return
	for item in cards:
		if typeof(item) == TYPE_DICTIONARY:
			var d: Dictionary = item
			var id := str(d.get("id", ""))
			if id != "":
				_cards_cache.append(d)
				_cards_by_id[id] = d


func get_catalog() -> Array[Dictionary]:
	_ensure_catalog()
	var out: Array[Dictionary] = []
	for c in _cards_cache:
		out.append(c.duplicate(true))
	return out


func get_card(card_id: String) -> Dictionary:
	_ensure_catalog()
	if not _cards_by_id.has(card_id):
		return {}
	return (_cards_by_id[card_id] as Dictionary).duplicate(true)


static func is_leap_year(year: int) -> bool:
	return (year % 4 == 0 and year % 100 != 0) or (year % 400 == 0)


static func days_in_month(year: int, month: int) -> int:
	match month:
		1, 3, 5, 7, 8, 10, 12:
			return 31
		4, 6, 9, 11:
			return 30
		2:
			return 29 if is_leap_year(year) else 28
		_:
			return 0


static func is_valid_iso_date(iso_date: String) -> bool:
	if iso_date.length() != 10:
		return false
	if iso_date[4] != "-" or iso_date[7] != "-":
		return false
	for idx in [0, 1, 2, 3, 5, 6, 8, 9]:
		var code := iso_date.unicode_at(idx)
		if code < 48 or code > 57:
			return false
	var y := int(iso_date.substr(0, 4))
	var m := int(iso_date.substr(5, 2))
	var d := int(iso_date.substr(8, 2))
	if y < 1970 or y > 9999 or m < 1 or m > 12:
		return false
	return d >= 1 and d <= days_in_month(y, m)


## Converts a validated YYYY-MM-DD date to civil day count since 1970-01-01 (Howard Hinnant algorithm).
static func iso_date_to_epoch_day(iso_date: String) -> int:
	if not is_valid_iso_date(iso_date):
		return -1
	var y := int(iso_date.substr(0, 4))
	var m := int(iso_date.substr(5, 2))
	var d := int(iso_date.substr(8, 2))
	if m <= 2:
		y -= 1
	var era := y / 400 if y >= 0 else (y - 399) / 400
	var yoe := y - era * 400
	var mp := m + (9 if m <= 2 else -3)
	var doy := (153 * mp + 2) / 5 + d - 1
	var doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe - 719468


static func is_consecutive_day(prev_iso: String, next_iso: String) -> bool:
	if not (is_valid_iso_date(prev_iso) and is_valid_iso_date(next_iso)):
		return false
	return iso_date_to_epoch_day(next_iso) - iso_date_to_epoch_day(prev_iso) == 1


static func today_iso_date() -> String:
	var dt := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(dt.get("year", 2027)), int(dt.get("month", 1)), int(dt.get("day", 1))]


## Deterministic 64-bit FNV-1a hash over UTF-8 bytes of "OUTHOUSE_AIRLIFT_DAILY_V1:" + iso_date.
## Returns 0 for invalid dates.
static func seed_from_date(iso_date: String) -> int:
	if not is_valid_iso_date(iso_date):
		return 0
	var payload := ("OUTHOUSE_AIRLIFT_DAILY_V1:" + iso_date).to_utf8_buffer()
	var h: int = _FNV_OFFSET_BASIS
	for b in payload:
		h = (h ^ int(b)) * _FNV_PRIME
	return h


static func _lcg_next(state: int) -> int:
	return (state * 1664525 + 1013904223) & 0xFFFFFFFF


static func _cards_conflict(card_a: Dictionary, card_b: Dictionary) -> bool:
	var id_a := str(card_a.get("id", ""))
	var id_b := str(card_b.get("id", ""))
	if id_a == id_b:
		return true
	var ca: Array = card_a.get("conflicts_with", [])
	var cb: Array = card_b.get("conflicts_with", [])
	return ca.has(id_b) or cb.has(id_a)


func build_daily_challenge(iso_date: String) -> Dictionary:
	if not is_valid_iso_date(iso_date):
		return {}
	_ensure_catalog()
	var seed_val := seed_from_date(iso_date)
	# Mix both 32-bit halves of the 64-bit FNV-1a hash into a deterministic 32-bit PRNG state.
	var rng_state: int = ((seed_val & 0xFFFFFFFF) ^ ((seed_val >> 32) & 0xFFFFFFFF)) & 0xFFFFFFFF
	if rng_state == 0:
		rng_state = 0x9E3779B9

	var drawn_cards: Array[Dictionary] = []
	var drawn_ids: Array[String] = []
	for category in CATEGORIES:
		var pool: Array[Dictionary] = []
		for card in _cards_cache:
			if str(card.get("category", "")) != category:
				continue
			var conflicted := false
			for existing in drawn_cards:
				if _cards_conflict(card, existing):
					conflicted = true
					break
			if not conflicted:
				pool.append(card)
		if pool.is_empty():
			return {}
		rng_state = _lcg_next(rng_state)
		var pick: Dictionary = pool[rng_state % pool.size()]
		drawn_cards.append(pick)
		drawn_ids.append(str(pick.get("id", "")))

	var aggregated := aggregate_modifiers(drawn_ids)
	return {
		"date": iso_date,
		"seed": seed_val,
		"modifier_ids": drawn_ids,
		"cards": drawn_cards.map(func(c: Dictionary) -> Dictionary: return c.duplicate(true)),
		"score_mult": float(aggregated["daily_score_mult"]),
		"params": aggregated,
	}


func aggregate_modifiers(modifier_ids: Array) -> Dictionary:
	_ensure_catalog()
	var out := {
		"wind_mult": 1.0,
		"wind_timer_min": 3.5,
		"wind_timer_max": 7.0,
		"gust_peak_mult": 1.35,
		"crosswind_flip": false,
		"crosswind_flip_jitter_deg": 0.0,
		"drain_scale_mult": 1.0,
		"porch_sweep_enabled": true,
		"porch_sweep_deg_s": 30.0,
		"porch_sweep_suspicion_per_s": 0.0,
		"dave_speed": DEFAULT_DAVE_SPEED,
		"dave_sight_m": DEFAULT_DAVE_SIGHT_M,
		"dave_sight_half_deg": DEFAULT_DAVE_SIGHT_HALF_DEG,
		"dave_grill_pause": DEFAULT_DAVE_GRILL_PAUSE,
		"sighting_per_second_mult": 1.0,
		"forget_seconds": DEFAULT_FORGET_SECONDS,
		"panic_rate_mult": 1.0,
		"double_drop_window_s": 0.0,
		"double_drop_mult": 1.0,
		"max_streak": 5,
		"ghost_bonus_points": 0,
		"ghost_bonus_time_s": 0.0,
		"moon_points_mult": 2.0,
		"moon_time_bonus_s": 14.0,
		"standard_points_mult": 1.0,
		"standard_time_bonus_s": 8.0,
		"tricks_points_mult": 1.0,
		"stunt_bonus_streak_threshold": 0,
		"daily_score_mult": 1.0,
	}
	var score_delta_sum := 0.0
	for raw_id in modifier_ids:
		var cid := str(raw_id)
		if not _cards_by_id.has(cid):
			continue
		var card: Dictionary = _cards_by_id[cid]
		score_delta_sum += float(card.get("score_mult_delta", 0.0))
		var p: Dictionary = card.get("params", {})
		if p.has("wind_mult"):
			out["wind_mult"] = float(out["wind_mult"]) * float(p["wind_mult"])
		if p.has("wind_timer_min"):
			out["wind_timer_min"] = float(p["wind_timer_min"])
		if p.has("wind_timer_max"):
			out["wind_timer_max"] = float(p["wind_timer_max"])
		if p.has("gust_peak_mult"):
			out["gust_peak_mult"] = float(p["gust_peak_mult"])
		if p.has("crosswind_flip"):
			out["crosswind_flip"] = bool(p["crosswind_flip"])
		if p.has("crosswind_flip_jitter_deg"):
			out["crosswind_flip_jitter_deg"] = float(p["crosswind_flip_jitter_deg"])
		if p.has("drain_scale_mult"):
			out["drain_scale_mult"] = float(out["drain_scale_mult"]) * float(p["drain_scale_mult"])
		if p.has("porch_sweep_enabled"):
			out["porch_sweep_enabled"] = bool(p["porch_sweep_enabled"])
		if p.has("porch_sweep_deg_s"):
			out["porch_sweep_deg_s"] = float(p["porch_sweep_deg_s"])
		if p.has("porch_sweep_suspicion_per_s"):
			out["porch_sweep_suspicion_per_s"] = float(p["porch_sweep_suspicion_per_s"])
		if p.has("dave_speed"):
			out["dave_speed"] = float(p["dave_speed"])
		if p.has("dave_sight_m"):
			out["dave_sight_m"] = float(p["dave_sight_m"])
		if p.has("dave_sight_range_mult"):
			out["dave_sight_m"] = float(out["dave_sight_m"]) * float(p["dave_sight_range_mult"])
		if p.has("dave_sight_half_deg"):
			out["dave_sight_half_deg"] = float(p["dave_sight_half_deg"])
		if p.has("dave_grill_pause"):
			out["dave_grill_pause"] = float(p["dave_grill_pause"])
		if p.has("sighting_per_second_mult"):
			out["sighting_per_second_mult"] = float(out["sighting_per_second_mult"]) * float(p["sighting_per_second_mult"])
		if p.has("forget_seconds"):
			out["forget_seconds"] = float(p["forget_seconds"])
		if p.has("panic_rate_mult"):
			out["panic_rate_mult"] = float(out["panic_rate_mult"]) * float(p["panic_rate_mult"])
		if p.has("double_drop_window_s"):
			out["double_drop_window_s"] = float(p["double_drop_window_s"])
		if p.has("double_drop_mult"):
			out["double_drop_mult"] = float(p["double_drop_mult"])
		if p.has("max_streak"):
			out["max_streak"] = maxi(int(out["max_streak"]), int(p["max_streak"]))
		if p.has("ghost_bonus_points"):
			out["ghost_bonus_points"] = int(out["ghost_bonus_points"]) + int(p["ghost_bonus_points"])
		if p.has("ghost_bonus_time_s"):
			out["ghost_bonus_time_s"] = float(out["ghost_bonus_time_s"]) + float(p["ghost_bonus_time_s"])
		if p.has("moon_points_mult"):
			out["moon_points_mult"] = float(p["moon_points_mult"])
		if p.has("moon_time_bonus_s"):
			out["moon_time_bonus_s"] = float(p["moon_time_bonus_s"])
		if p.has("standard_points_mult"):
			out["standard_points_mult"] = float(p["standard_points_mult"])
		if p.has("standard_time_bonus_s"):
			out["standard_time_bonus_s"] = float(p["standard_time_bonus_s"])
		if p.has("tricks_points_mult"):
			out["tricks_points_mult"] = float(out["tricks_points_mult"]) * float(p["tricks_points_mult"])
		if p.has("stunt_bonus_streak_threshold"):
			out["stunt_bonus_streak_threshold"] = int(p["stunt_bonus_streak_threshold"])
	out["daily_score_mult"] = clampf(1.0 + score_delta_sum, SCORE_MULT_MIN, SCORE_MULT_MAX)
	return out


## ---- Endless Streak Mode Rules -------------------------------------------------------------------

static func start_endless_state() -> Dictionary:
	return {
		"rush_time_left": 75.0,
		"streak": 1,
		"wave": 1,
		"deliveries": 0,
		"sightings_in_leg": 0,
	}


static func compute_endless_wave(deliveries: int) -> int:
	return 1 + int(maxi(0, deliveries) / 3)


static func endless_wave_params(deliveries: int, through_moon: bool = false) -> Dictionary:
	var wave := compute_endless_wave(deliveries)
	var wind_scale := minf(2.2, 1.0 + float(wave - 1) * 0.12)
	var panic_rate_scale := minf(2.0, 1.0 + float(wave - 1) * 0.10)
	var base_bonus := 14.0 if through_moon else 8.0
	var delivery_time_bonus := maxf(4.0, base_bonus - float(wave - 1) * 0.5)
	return {
		"wave": wave,
		"wind_scale": wind_scale,
		"panic_rate_scale": panic_rate_scale,
		"delivery_time_bonus": delivery_time_bonus,
	}


static func evaluate_delivery_scoring(
	params: Dictionary,
	base_points: int,
	through_moon: bool,
	current_streak: int,
	elapsed_since_prev_s: float = -1.0,
	sightings_in_leg: int = 0,
	tricks_in_leg: int = 0
) -> Dictionary:
	var double_window := float(params.get("double_drop_window_s", 0.0))
	var combo_mult := 1.0
	if double_window > 0.0 and elapsed_since_prev_s >= 0.0 and elapsed_since_prev_s <= double_window:
		combo_mult = float(params.get("double_drop_mult", 2.0))

	var drop_mult := float(params.get("moon_points_mult", 2.0)) if through_moon else float(params.get("standard_points_mult", 1.0))
	var score_mult := float(params.get("daily_score_mult", 1.0))
	var core_points := int(round(float(base_points) * drop_mult * combo_mult * float(maxi(1, current_streak)) * score_mult))

	var ghost_pts := 0
	var ghost_time := 0.0
	if sightings_in_leg == 0 and int(params.get("ghost_bonus_points", 0)) > 0:
		ghost_pts = int(params.get("ghost_bonus_points", 0))
		ghost_time = float(params.get("ghost_bonus_time_s", 0.0))

	var time_bonus := (float(params.get("moon_time_bonus_s", 14.0)) if through_moon else float(params.get("standard_time_bonus_s", 8.0))) + ghost_time

	var max_streak := int(params.get("max_streak", 5))
	var streak_step := 1
	var stunt_thresh := int(params.get("stunt_bonus_streak_threshold", 0))
	if stunt_thresh > 0 and tricks_in_leg >= stunt_thresh:
		streak_step += 1
	var next_streak := mini(max_streak, maxi(1, current_streak) + streak_step)

	return {
		"points": core_points + ghost_pts,
		"core_points": core_points,
		"combo_mult": combo_mult,
		"ghost_bonus_points": ghost_pts,
		"ghost_bonus_time_s": ghost_time,
		"time_bonus_s": time_bonus,
		"next_streak": next_streak,
		"max_streak": max_streak,
	}


## ---- Versioned Local Save / Load & Calendar Streak -----------------------------------------------

static func default_save_data() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"endless": {
			"best_score": 0,
			"best_deliveries": 0,
			"best_streak_chain": 1,
			"best_wave": 1,
			"total_runs": 0,
		},
		"daily": {
			"current_daily_streak": 0,
			"best_daily_streak": 0,
			"last_clear_date": "",
			"history": {},
		},
	}


func load_save() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return default_save_data()
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return default_save_data()
	var raw := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(raw) != OK:
		return default_save_data()
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return default_save_data()
	var d: Dictionary = parsed
	if int(d.get("schema_version", 0)) != SCHEMA_VERSION:
		return default_save_data()
	var endless: Variant = d.get("endless", null)
	var daily: Variant = d.get("daily", null)
	if typeof(endless) != TYPE_DICTIONARY or typeof(daily) != TYPE_DICTIONARY:
		return default_save_data()
	var out := default_save_data()
	for k in (out["endless"] as Dictionary).keys():
		if (endless as Dictionary).has(k):
			out["endless"][k] = int((endless as Dictionary)[k])
	out["daily"]["current_daily_streak"] = int((daily as Dictionary).get("current_daily_streak", 0))
	out["daily"]["best_daily_streak"] = int((daily as Dictionary).get("best_daily_streak", 0))
	out["daily"]["last_clear_date"] = str((daily as Dictionary).get("last_clear_date", ""))
	var raw_hist: Variant = (daily as Dictionary).get("history", {})
	if typeof(raw_hist) == TYPE_DICTIONARY:
		out["daily"]["history"] = _prune_history(raw_hist as Dictionary)
	return out


static func _prune_history(history: Dictionary) -> Dictionary:
	var keys: Array[String] = []
	for k in history.keys():
		var ks := str(k)
		if is_valid_iso_date(ks):
			keys.append(ks)
	keys.sort()
	var start := maxi(0, keys.size() - MAX_HISTORY_DAYS)
	var pruned := {}
	for i in range(start, keys.size()):
		pruned[keys[i]] = history[keys[i]]
	return pruned


func save_data(data: Dictionary) -> bool:
	var clean := data.duplicate(true)
	clean["schema_version"] = SCHEMA_VERSION
	if clean.has("daily") and typeof(clean["daily"]) == TYPE_DICTIONARY:
		var hist: Variant = clean["daily"].get("history", {})
		if typeof(hist) == TYPE_DICTIONARY:
			clean["daily"]["history"] = _prune_history(hist as Dictionary)
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(clean))
	f.close()
	return true


func record_daily_run(iso_date: String, run_score: int, run_deliveries: int) -> Dictionary:
	var data := load_save()
	var challenge := build_daily_challenge(iso_date)
	if challenge.is_empty():
		return data
	var daily: Dictionary = data["daily"]
	var history: Dictionary = daily["history"]
	var cleared_now := run_deliveries >= DAILY_CLEAR_DELIVERIES
	if not history.has(iso_date):
		history[iso_date] = {
			"seed": int(challenge["seed"]),
			"modifier_ids": challenge["modifier_ids"],
			"score_mult": float(challenge["score_mult"]),
			"first_attempt_score": run_score,
			"best_score": run_score,
			"best_deliveries": run_deliveries,
			"cleared": cleared_now,
			"attempts": 1,
		}
	else:
		var rec: Dictionary = history[iso_date]
		rec["best_score"] = maxi(int(rec.get("best_score", 0)), run_score)
		rec["best_deliveries"] = maxi(int(rec.get("best_deliveries", 0)), run_deliveries)
		rec["cleared"] = bool(rec.get("cleared", false)) or cleared_now
		rec["attempts"] = int(rec.get("attempts", 0)) + 1
		history[iso_date] = rec

	if cleared_now:
		var last_clear := str(daily.get("last_clear_date", ""))
		if last_clear == "" or iso_date >= last_clear:
			if last_clear == iso_date:
				# Same-day replay: keep current_daily_streak unchanged.
				pass
			elif is_consecutive_day(last_clear, iso_date):
				daily["current_daily_streak"] = int(daily.get("current_daily_streak", 0)) + 1
			else:
				daily["current_daily_streak"] = 1
			daily["last_clear_date"] = iso_date
			daily["best_daily_streak"] = maxi(int(daily.get("best_daily_streak", 0)), int(daily["current_daily_streak"]))

	daily["history"] = _prune_history(history)
	data["daily"] = daily
	save_data(data)
	return data


## Returns the active daily streak as of ref_iso_date, or 0 if a day was missed since last_clear_date.
static func active_daily_streak(daily_save: Dictionary, ref_iso_date: String) -> int:
	var streak_val := int(daily_save.get("current_daily_streak", 0))
	if streak_val <= 0:
		return 0
	var last_clear := str(daily_save.get("last_clear_date", ""))
	if last_clear == "" or last_clear == ref_iso_date or is_consecutive_day(last_clear, ref_iso_date):
		return streak_val
	return 0


func record_endless_run(run_score: int, run_deliveries: int, best_streak_chain: int, best_wave: int) -> Dictionary:
	var data := load_save()
	var endless: Dictionary = data["endless"]
	endless["best_score"] = maxi(int(endless.get("best_score", 0)), run_score)
	endless["best_deliveries"] = maxi(int(endless.get("best_deliveries", 0)), run_deliveries)
	endless["best_streak_chain"] = maxi(int(endless.get("best_streak_chain", 1)), best_streak_chain)
	endless["best_wave"] = maxi(int(endless.get("best_wave", 1)), best_wave)
	endless["total_runs"] = int(endless.get("total_runs", 0)) + 1
	data["endless"] = endless
	save_data(data)
	return data
