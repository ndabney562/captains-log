extends Node
class_name MissionDirector
## Runs the game: the title, the five chapters (outhouse, drone errand, outhouse again) and the 90-second rush.
## StoryChapters holds the words and numbers, ThroneRoomController the outhouse, FPVHud every screen.

signal hud_updated(state: Dictionary)
signal toast_requested(message: String, is_alert: bool)
signal stunt_triggered(title: String, pts_text: String, accent: Color)
signal rush_completed(summary: Dictionary)
signal captain_log_completed(entry: Dictionary)

const DROP_HINT := "You're over it. Press F to drop."
const ITEM_NAMES := {"tp": "toilet paper", "plunger": "plunger", "phone": "phone charger", "spray": "bug spray", "coffee": "hot coffee", "chili": "store-bought chili"}

const REQUEST_QUOTES := {
	"tp": ["The tube is empty. Send a roll.", "Two squares left. I counted twice.", "Paper, please. Not in the mud."],
	"plunger": ["Don't ask. Bring the plunger.", "I need the plunger and your silence."],
	"phone": ["One percent, mid-scroll. Bring the charger.", "My phone is dying and I refuse to read the shampoo."],
	"spray": ["There is a horsefly in here with opinions.", "The mosquitoes have organised. Bug spray."],
	"coffee": ["Hot coffee, please. Level.", "I am fading. Coffee, and no barrel rolls."],
}
const PANIC_45_QUOTES: Array[String] = ["I can hear the propellers. Why are they so far away?", "Any time now."]
const PANIC_75_QUOTES: Array[String] = ["I can no longer feel my legs.", "I am looking at the curtains."]
const PANIC_90_QUOTES: Array[String] = ["Ten more seconds and I use a sock.", "Tell my wife it was the sushi."]
const STUNT_REACT_QUOTES: Array[String] = ["Was that a trick? I am fighting for my life in here.", "Lovely flying. Terrible service."]
const MUD_RUIN_QUOTES: Array[String] = ["That went in the mud. There is a fresh one on the table.", "I don't have time for a rinse cycle. Get another one."]

## Flying low past things in the yard. chaos is how much suspicion it raises.
const TRICKS := {
	"line": ["Under the clothesline.", 150, 0.0], "roof": ["Skimmed the shed roof.", 150, 0.0],
	"low": ["Fast and very low.", 120, 0.0], "mill": ["Past the windmill.", 200, 0.0], "hawk": ["Flew with the hawk.", 250, 0.0],
	"gnome": ["The gnome is airborne. It was a prized gnome.", 200, 12.0],
	"grill": ["Ash all over the brisket.", 250, 16.0], "dad": ["Big Dave ducked. He is not laughing.", 180, 14.0],
}
const TIP_WATCHED := "Big Dave is watching the yard. Stay low."
const TIP_SEEN := "Big Dave sees the drone. Get low, or get behind him."
const LONGEST_TIP := "Judging in 1:15. Big Dave sees the drone. Get low, or get behind him."

const DIGNITY_PER_SECOND := 0.45
const SIGHTING := 20.0
const SIGHTING_PER_SECOND := 16.0
## He has to lose sight of it this long before a new look counts as being seen again.
const FORGET_SECONDS := 2.5
const LOOSE_SECONDS := 5.0
const TABLE_DROP := Vector3(5.6, 0.9, -10.4)
const OUTHOUSE_DROP := Vector3(0.0, 1.8, -38.4)
const TITLE_DRONE := Vector3(0.55, 3.05, -35.4)

@export var drone_path: NodePath
@export var outhouse_path: NodePath
@export var hud_path: NodePath
@export var world_env_path: NodePath
@export var sun_path: NodePath
@export var mud_puddle_pos: Vector3 = Vector3(0.65, 0.05, -36.8)
@export var mud_puddle_radius: float = 1.75

var drone: DroneController
var outhouse: OuthouseZone
var hud: FPVHud
var world_env: WorldEnvironment
var sun: DirectionalLight3D
var throne: ThroneRoomController
var world: HomesteadWorldBuilder
var upgrades: UpgradeManager
var sfx: SfxSynth
var haptics: HapticsFeedback
var audio: AudioManager
var title_cam: Camera3D

## title, log, outhouse, flying or over (an end page is up)
var phase: String = ""
var chapter_i: int = 0
var chapter_seconds: float = 0.0
var errand_left: float = 0.0
var caught_reason: String = ""
var is_rush_mode: bool = false
var is_story_mode: bool = true
var is_daily_challenge: bool = false
var is_endless_mode: bool = false
var daily_director: DailyChallengeDirector = null
var active_daily_date: String = ""
var active_daily_cards: Array[Dictionary] = []
var active_challenge_params: Dictionary = {}
var endless_wave: int = 1
var endless_best_streak: int = 1

var items: Array[PayloadItem] = []
var current_req: PayloadItem = null
var current_quote: String = ""
var weather_idx: int = 0
var score: int = 0
var streak: int = 1
var deliveries: int = 0
var panic_pct: float = 8.0
var rush_time_left: float = 90.0
var rush_bullseyes: int = 0

var _panic_stage: int = 0
var _wind_timer: float = 0.0
var _wind_target: Vector3 = Vector3(0.8, 0.0, 0.25)
var _wind_base: float = 1.0
var _run_timer: float = 0.0
var _tricks_done := {}
var _stunt_chatter_cd: float = 0.0
var _loose_time: float = 0.0
var _seen_now: bool = false
var _unseen_for: float = 99.0
var _excuse_later: String = ""
var _title_time: float = 0.0
var _chili_swapped: bool = false
var _chili_remaining_s: float = 0.0
var _low_pass_near_dave_s: float = 0.0
var _low_pass_max_s: float = 0.0
var _low_pass_awarded: bool = false
var _drone_sightings: int = 0
var _dave_bark_cd: float = 12.0
var _sightings_in_leg: int = 0
var _rush_elapsed_s: float = 0.0
var _last_delivery_elapsed_s: float = -1.0
var _porch_sweep_angle_deg: float = 0.0

func _ready() -> void:
	drone = get_node(drone_path) as DroneController
	outhouse = get_node(outhouse_path) as OuthouseZone
	hud = get_node(hud_path) as FPVHud
	world_env = get_node(world_env_path) as WorldEnvironment
	sun = get_node(sun_path) as DirectionalLight3D
	world = get_node_or_null("../HomesteadWorldBuilder") as HomesteadWorldBuilder

	for n in get_tree().get_nodes_in_group("payload_items"):
		if n is PayloadItem:
			items.append(n)
	var chili := ChiliCan.new()
	chili.position = Vector3(1.12, 1.24, -3.2)
	get_node("../SupplyItems").add_child(chili)
	items.append(chili)
	for it in items:
		it.ruined.connect(_on_item_ruined)

	outhouse.payload_delivered.connect(func(item: PayloadItem, through_moon: bool) -> void: _on_payload_landed(item, through_moon, StoryChapters.OUTHOUSE))
	drone.battery_depleted.connect(_on_battery_depleted)
	drone.drop_target_locked.connect(func() -> void:
		sfx.play_target_lock()
		haptics.pulse_lock())

	sfx = SfxSynth.new()
	sfx.name = "SfxSynth"
	add_child(sfx)
	haptics = HapticsFeedback.new()
	haptics.name = "HapticsFeedback"
	add_child(haptics)
	audio = AudioManager.new()
	audio.name = "AudioManager"
	add_child(audio)
	_start_grill_sizzle.call_deferred()

	upgrades = UpgradeManager.new()
	upgrades.name = "UpgradeManager"
	add_child(upgrades)
	daily_director = DailyChallengeDirector.new()
	upgrades.upgrades_changed.connect(_sync_upgrades_to_drone)
	_sync_upgrades_to_drone(upgrades.unlocked)
	hud.upgrades = upgrades

	throne = ThroneRoomController.new()
	throne.name = "ThroneRoomController"
	get_parent().add_child.call_deferred(throne)
	throne.crisis_triggered.connect(_on_errand)
	throne.strain_redlined.connect(func() -> void:
		_alert_buzz()
		toast_requested.emit("Too much. Breathe.", true))
	throne.session_completed.connect(_on_chapter_won)
	throne.caught.connect(_on_caught)
	throne.door_kicked.connect(func() -> void:
		audio.play_door_thud()
		haptics.pulse_stunt()
		toast_requested.emit("Just a second!", false))
	throne.excuse_sent.connect(func(reply: Dictionary) -> void:
		_excuse_later = reply["later"]
		upgrades.texts_answered += 1
		upgrades.save_stats()
		_evaluate_and_toast_achievements(false, true)
		sfx.play_pickup()
		haptics.pulse_hook())
	throne.text_received.connect(func() -> void: audio.play_text_chime())
	throne.braced.connect(func() -> void:
		haptics.pulse_hook()
		toast_requested.emit("Deep breath. Hold it together.", false))
	throne.inlaw_alert.connect(func(msg: String) -> void:
		_alert_buzz()
		toast_requested.emit(msg, true))

	_connect_hud()
	title_cam = Camera3D.new()
	title_cam.name = "TitleCamera"
	title_cam.fov = 46.0
	title_cam.far = 1000.0
	add_child(title_cam)
	_aim_title_cam()
	get_window().size_changed.connect(_aim_title_cam)
	current_req = items[0]
	apply_settings()
	show_title.call_deferred()

func _connect_hud() -> void:
	hud_updated.connect(hud.update_telemetry)
	toast_requested.connect(hud.show_line)
	stunt_triggered.connect(func(title: String, points: String, _c: Color) -> void: hud.show_line(title + ("  " + points if is_rush_mode else "")))
	rush_completed.connect(hud.show_rush_end)
	captain_log_completed.connect(hud.show_chapter_end)
	hud.chapter_chosen.connect(open_chapter)
	hud.rush_chosen.connect(start_rush)
	hud.daily_chosen.connect(start_daily_challenge)
	hud.endless_chosen.connect(start_endless_streak)
	hud.log_closed.connect(func() -> void: begin_chapter(chapter_i))
	hud.retry_chosen.connect(func() -> void:
		if is_daily_challenge: start_daily_challenge(active_daily_date)
		elif is_endless_mode: start_endless_streak()
		elif is_rush_mode: start_rush()
		else: begin_chapter(chapter_i))
	hud.next_chosen.connect(_on_next)
	hud.upgrade_chosen.connect(func(i: int) -> void:
		upgrades.grant(i)
		sfx.play_pickup()
		open_chapter(_after_pick))
	hud.title_chosen.connect(show_title)
	hud.launch_pressed.connect(launch_drone_from_throne)
	hud.flight_resumed.connect(drone._set_mouse_capture.bind(true))
	hud.home_pressed.connect(send_home)
	hud.camera_pressed.connect(drone.cycle_camera_mode)
	hud.door_pressed.connect(throne.kick_door_shut)
	hud.reply_pressed.connect(throne.send_reply)
	hud.push_changed.connect(throne.set_pushing)
	hud.brace_pressed.connect(throne.brace)
	hud.settings_changed.connect(apply_settings)
	hud.sound_moved.connect(audio.set_muted.bind(false))

func apply_settings() -> void:
	drone.mouse_sensitivity = 0.0020 * upgrades.mouse_sens_mult
	drone.base_fov = clampf(upgrades.base_fov, 70.0, 105.0)
	AudioServer.set_bus_volume_db(0, -80.0 if upgrades.master_vol <= 0.01 else linear_to_db(upgrades.master_vol))

func _start_grill_sizzle() -> void:
	if world != null:
		audio.start_grill_sizzle(world.get_grill_position() + Vector3(0.0, 0.2, 0.0), world)

func _alert_buzz() -> void:
	sfx.play_alert()
	haptics.pulse_alert()

# ---- the title and the pages between chapters -----------------------------------------------------------------

## Held upright, the outhouse stands above the title instead of beside it.
func _aim_title_cam() -> void:
	var size := get_window().size
	var wide := size.x > size.y
	title_cam.fov = 46.0 if wide else 58.0
	title_cam.global_position = Vector3(-1.2, 0.9, -31.2)
	title_cam.look_at(Vector3(2.4, 2.6, -40.0) if wide else Vector3(0.75, 0.1, -40.0))

func show_title() -> void:
	_clear_yard()
	phase = "title"
	_apply_weather(0)
	drone.global_position = TITLE_DRONE
	drone.visual_rig.visible = true
	drone.visual_rig.rotation = Vector3(-0.12, 0.0, 0.05)
	drone.hide_optics()
	title_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hover_on_title(0.0)
	hud.show_title(upgrades.chapters_done)

## Everything back where it belongs, nobody flying, nothing moving indoors.
func _clear_yard() -> void:
	throne.exit_to_drone_view()
	drone.set_parked(true)
	drone.reset_to_pad()
	for it in items:
		it.respawn_to_table()
		it.visible = it.item_id != "chili"
	outhouse.panic_level = 0.0
	_loose_time = 0.0
	_seen_now = false
	_unseen_for = 99.0

func _hover_on_title(delta: float) -> void:
	_title_time += delta
	var bob := Vector3(sin(_title_time * 0.7) * 0.03, sin(_title_time * 1.3) * 0.045, 0.0)
	drone.global_position = TITLE_DRONE + bob
	drone.spin_props(delta, 60.0)
	items[0].global_position = TITLE_DRONE + bob * 0.8 + Vector3(0.0, -0.62, 0.0)

func open_chapter(i: int) -> void:
	i = clampi(i, 0, StoryChapters.count() - 1)
	if upgrades.pick_waiting():
		_after_pick = i
		hud.show_upgrades(upgrades.unlocked)
		return
	chapter_i = i
	if phase != "title":
		show_title()
	phase = "log"
	is_rush_mode = false
	is_story_mode = true
	hud.show_log_page(chapter_i, upgrades.last_excuse_line if chapter_i > 0 and chapter_i == upgrades.chapters_done else "")

## The chapter to open once the free upgrade is chosen.
var _after_pick := 0

func _on_next() -> void:
	if chapter_i >= StoryChapters.count() - 1: show_title()
	else: open_chapter(chapter_i + 1)

# ---- a chapter ------------------------------------------------------------------------------------------------

func apply_challenge_modifiers(params: Dictionary) -> void:
	active_challenge_params = params.duplicate(true)
	if world != null and world.get_dave() != null:
		world.get_dave().apply_challenge_params(active_challenge_params)

func clear_challenge_modifiers() -> void:
	active_challenge_params.clear()
	is_daily_challenge = false
	is_endless_mode = false
	active_daily_date = ""
	active_daily_cards.clear()
	endless_wave = 1
	endless_best_streak = 1
	_sightings_in_leg = 0
	_rush_elapsed_s = 0.0
	_last_delivery_elapsed_s = -1.0
	if world != null and world.get_dave() != null:
		world.get_dave().reset_challenge_params()

func begin_chapter(i: int) -> void:
	clear_challenge_modifiers()
	chapter_i = i
	is_story_mode = true
	is_rush_mode = false
	caught_reason = ""
	chapter_seconds = 0.0
	errand_left = 0.0
	_excuse_later = ""
	_chili_swapped = false
	_chili_remaining_s = 0.0
	_low_pass_near_dave_s = 0.0
	_low_pass_max_s = 0.0
	_low_pass_awarded = false
	_drone_sightings = 0
	_dave_bark_cd = 12.0
	_clear_yard()
	var ch := StoryChapters.at(i)
	drone.battery_pct = float(ch["battery"])
	drone.drain_scale = float(ch["drain"])
	_apply_weather(int(ch["weather"]))
	_wind_base = float(ch["wind"])
	hud.close_page()
	phase = "outhouse"
	throne.start_chapter(i)

func _on_errand(_i: int) -> void:
	var e := throne.errand()
	for it in items:
		if it.item_id == e["item"]: current_req = it
	current_req.visible = true
	errand_left = float(e.get("limit", 0.0))
	_alert_buzz()

func goal_place() -> String:
	return str(throne.errand().get("to", StoryChapters.OUTHOUSE)) if is_story_mode else StoryChapters.OUTHOUSE

func goal_position() -> Vector3:
	if goal_place() == StoryChapters.CHILI_TABLE:
		return TABLE_DROP + Vector3(0.0, HomesteadWorldBuilder.get_terrain_height(TABLE_DROP.x, TABLE_DROP.z), 0.0)
	return OUTHOUSE_DROP

func launch_drone_from_throne() -> void:
	if phase != "outhouse" or not throne.waiting_for_supply:
		return
	throne.exit_to_drone_view()
	drone.reset_to_pad()
	_take_off()
	sfx.play_radio_squelch()

func _take_off() -> void:
	phase = "flying"
	_run_timer = 0.0
	_tricks_done.clear()
	drone.drop_target = goal_position()
	drone.drop_radius = 1.9 if goal_place() == StoryChapters.CHILI_TABLE else 2.65
	drone.set_parked(false)
	drone._apply_camera_mode()
	if not hud.touch:
		drone._set_mouse_capture(true)

func send_home() -> void:
	if phase != "flying": return
	drone.reset_to_pad()
	toast_requested.emit("Back on its pad.", false)

func _land() -> void:
	drone.set_parked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_caught(reason: String) -> void:
	if phase not in ["outhouse", "flying"] or is_rush_mode: return
	phase = "over"
	caught_reason = reason
	throne.is_active = false
	_land()
	_alert_buzz()
	hud.show_caught({"line": StoryChapters.caught_line(reason, chapter_i), "seconds": chapter_seconds, "seen": throne.times_seen})

func _on_chapter_won() -> void:
	phase = "over"
	var grade := StoryChapters.grade(throne.composure_pct, throne.times_seen)
	if chapter_i >= upgrades.chapters_done: upgrades.last_excuse_line = _excuse_later
	upgrades.finish_chapter(chapter_i, grade)
	var unlocked_titles := _evaluate_and_toast_achievements(true, false)
	audio.play_flush_fanfare()
	haptics.pulse_delivery(true)
	captain_log_completed.emit({"line": StoryChapters.at(chapter_i)["won"], "seconds": chapter_seconds, "seen": throne.times_seen, "grade": grade,
		"next": "" if chapter_i == StoryChapters.count() - 1 else StoryChapters.at(chapter_i + 1)["title"],
		"achievements": unlocked_titles})


func _evaluate_and_toast_achievements(won_now: bool, emit_toast: bool = true) -> Array[String]:
	var ch_id := str(StoryChapters.at(chapter_i).get("id", ""))
	var stats := {
		"won": won_now,
		"chapter_id": ch_id,
		"times_seen": throne.times_seen,
		"drone_times_seen": _drone_sightings,
		"grades": upgrades.grades,
		"chili_swapped": _chili_swapped,
		"chili_remaining_s": _chili_remaining_s,
		"battery": drone.battery_pct,
		"won_ids": upgrades.won_chapter_ids,
		"texts_answered": upgrades.texts_answered,
		"stealth_near_dave_s": _low_pass_max_s,
		"chapters_done": upgrades.chapters_done,
	}
	var titles: Array[String] = []
	for ach_id in upgrades.record_achievements(stats):
		var meta := StoryChapters.achievement_by_id(ach_id)
		var title := str(meta.get("title", ach_id))
		titles.append(title)
		if emit_toast:
			toast_requested.emit("Achievement unlocked: %s" % title, false)
	return titles

# ---- the 90-second rush ---------------------------------------------------------------------------------------

func start_rush(show_hint: bool = true) -> void:
	clear_challenge_modifiers()
	is_story_mode = false
	is_rush_mode = true
	rush_time_left = 90.0
	rush_bullseyes = 0
	score = 0
	deliveries = 0
	streak = 1
	_clear_yard()
	drone.battery_pct = 100.0
	drone.drain_scale = 1.0
	_apply_weather(0)
	hud.close_page()
	_pick_next_request()
	_take_off()
	if show_hint:
		toast_requested.emit("Deliveries add 8 seconds. Through the moon adds 14.", false)

func start_daily_challenge(iso_date: String = "") -> Dictionary:
	if daily_director == null:
		daily_director = DailyChallengeDirector.new()
	var target_date := iso_date if iso_date != "" else DailyChallengeDirector.today_iso_date()
	var challenge := daily_director.build_daily_challenge(target_date)
	if challenge.is_empty():
		return {}
	start_rush(false)
	is_daily_challenge = true
	active_daily_date = target_date
	active_daily_cards.clear()
	for c in challenge.get("cards", []):
		if typeof(c) == TYPE_DICTIONARY:
			active_daily_cards.append(c)
	apply_challenge_modifiers(challenge["params"])
	drone.drain_scale = float(active_challenge_params.get("drain_scale_mult", 1.0))
	var std_s := int(round(float(active_challenge_params.get("standard_time_bonus_s", 8.0))))
	var moon_s := int(round(float(active_challenge_params.get("moon_time_bonus_s", 14.0))))
	toast_requested.emit("Daily Challenge: deliveries add %ds. Through the moon adds %ds." % [std_s, moon_s], false)
	return challenge

func start_endless_streak() -> void:
	if daily_director == null:
		daily_director = DailyChallengeDirector.new()
	start_rush(false)
	is_endless_mode = true
	var init_state := DailyChallengeDirector.start_endless_state()
	rush_time_left = float(init_state["rush_time_left"])
	streak = int(init_state["streak"])
	endless_wave = int(init_state["wave"])
	endless_best_streak = 1
	_sightings_in_leg = 0
	toast_requested.emit("Endless Streak: deliveries add time, shrinking each wave.", false)

func _pick_next_request() -> void:
	if deliveries == 0:
		current_req = items[0]
	else:
		var pool: Array[PayloadItem] = []
		for idx: int in mini(5, items.size()):
			if items[idx] != current_req:
				pool.append(items[idx])
		current_req = pool[randi() % pool.size()] if not pool.is_empty() else items[randi() % mini(5, items.size())]
	panic_pct = 8.0
	_panic_stage = 0
	_say(REQUEST_QUOTES[current_req.item_id])

func _step_rush(delta: float) -> void:
	_rush_elapsed_s += delta
	rush_time_left = maxf(0.0, rush_time_left - delta)
	if rush_time_left <= 0.0:
		phase = "over"
		_land()
		var best := false
		var best_score := score
		var daily_streak := 0
		if is_daily_challenge and active_daily_date != "" and daily_director != null:
			var prior_save := daily_director.load_save()
			var prior_hist: Dictionary = (prior_save.get("daily", {}) as Dictionary).get("history", {})
			var had_prior := prior_hist.has(active_daily_date)
			var prior_best := int((prior_hist.get(active_daily_date, {}) as Dictionary).get("best_score", 0))
			var saved := daily_director.record_daily_run(active_daily_date, score, deliveries)
			daily_streak = DailyChallengeDirector.active_daily_streak(saved.get("daily", {}) as Dictionary, active_daily_date)
			best = (not had_prior and score > 0) or score > prior_best
			best_score = maxi(prior_best, score)
		elif is_endless_mode and daily_director != null:
			var prior_save := daily_director.load_save()
			var prior_endless: Dictionary = prior_save.get("endless", {})
			var prior_best := int(prior_endless.get("best_score", 0))
			var had_prior := int(prior_endless.get("total_runs", 0)) > 0
			daily_director.record_endless_run(score, deliveries, endless_best_streak, endless_wave)
			best = (not had_prior and score > 0) or score > prior_best
			best_score = maxi(prior_best, score)
		else:
			best = upgrades.record_rush_finish(score, deliveries)
			best_score = upgrades.best_rush_score
		sfx.play_delivery(true)
		haptics.pulse_delivery(true)
		var mod_titles: Array[String] = []
		for c in active_daily_cards:
			mod_titles.append(str(c.get("title", c.get("name", c.get("id", "")))))
		rush_completed.emit({
			"score": score,
			"deliveries": deliveries,
			"bullseyes": rush_bullseyes,
			"is_new_best": best,
			"best_score": best_score,
			"mode": "daily" if is_daily_challenge else ("endless" if is_endless_mode else "rush"),
			"cleared": deliveries >= DailyChallengeDirector.DAILY_CLEAR_DELIVERIES,
			"daily_streak": daily_streak,
			"endless_wave": endless_wave,
			"endless_best_streak": endless_best_streak,
			"modifiers": mod_titles,
		})
		return
	var panic_mult := float(active_challenge_params.get("panic_rate_mult", 1.0))
	if is_endless_mode:
		var ew := DailyChallengeDirector.endless_wave_params(deliveries, false)
		endless_wave = int(ew["wave"])
		panic_mult *= float(ew["panic_rate_scale"])
	panic_pct = minf(100.0, panic_pct + minf(1.8, 0.72 + deliveries * 0.12) * panic_mult * delta)
	outhouse.panic_level = panic_pct
	if _panic_stage < 3 and panic_pct >= [45.0, 75.0, 90.0][_panic_stage]:
		_say([PANIC_45_QUOTES, PANIC_75_QUOTES, PANIC_90_QUOTES][_panic_stage])
		_panic_stage += 1
	if panic_pct >= 100.0:
		toast_requested.emit("I used the sock.", true)
		streak = 1
		panic_pct = 20.0
		_panic_stage = 0

func _say(pool: Array) -> void:
	current_quote = pool[randi() % pool.size()]
	sfx.play_radio_squelch()
	toast_requested.emit(current_quote, false)

# ---- every tick -----------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_step_wind(delta)
	if phase == "title" or phase == "log":
		_hover_on_title(delta)
	elif phase in ["outhouse", "flying"]:
		if is_story_mode: chapter_seconds += delta
		if phase == "flying": _step_flight(delta)
	_emit_state()

func _step_wind(delta: float) -> void:
	_wind_timer -= delta
	if _wind_timer <= 0.0:
		var t_min := float(active_challenge_params.get("wind_timer_min", 3.5))
		var t_max := float(active_challenge_params.get("wind_timer_max", 7.0))
		_wind_timer = randf_range(t_min, t_max)
		var turn := randf() * TAU
		if bool(active_challenge_params.get("crosswind_flip", false)) and _wind_target.length_squared() > 0.001:
			var jitter_rad := deg_to_rad(float(active_challenge_params.get("crosswind_flip_jitter_deg", 25.0)))
			turn = atan2(_wind_target.z, _wind_target.x) + PI + randf_range(-jitter_rad, jitter_rad)
		var wind_mult := float(active_challenge_params.get("wind_mult", 1.0))
		if is_endless_mode:
			wind_mult *= float(DailyChallengeDirector.endless_wave_params(deliveries, false)["wind_scale"])
		var peak_mult := float(active_challenge_params.get("gust_peak_mult", 1.35))
		var strength := _wind_base * wind_mult * randf_range(0.55, peak_mult)
		_wind_target = Vector3(cos(turn) * strength, 0.0, sin(turn) * strength)
	drone.wind_vector = drone.wind_vector.lerp(_wind_target, delta * 0.7)

func _step_flight(delta: float) -> void:
	_pick_up()
	_step_loose_item(delta)
	if phase != "flying": return
	_stunt_chatter_cd -= delta
	if drone.carried_item != null:
		_run_timer += delta
		_check_tricks()
	if phase != "flying": return
	if is_rush_mode:
		if is_daily_challenge or is_endless_mode:
			_step_sighting(delta)
			_step_porch_sweep(delta)
		_step_rush(delta)
		return
	_step_sighting(delta)
	throne.lose_dignity(DIGNITY_PER_SECOND * delta)
	if phase == "flying" and errand_left > 0.0:
		errand_left -= delta
		if errand_left <= 0.0: throne.get_caught("late")

## The wanted item hooks itself on when the drone passes low over the table.
func _pick_up() -> void:
	if drone.carried_item != null or not current_req.is_on_table: return
	var to := drone.global_position - current_req.global_position
	if Vector2(to.x, to.z).length() < drone.auto_hook_radius and to.y > -0.4 and to.y < 2.4:
		drone.hook_item(current_req)
		_run_timer = 0.0
		_tricks_done.clear()
		audio.play_tp_snap()
		haptics.pulse_hook()

## Whatever is dropped and not delivered: ruined in the mud, landed on the picnic table, or back to the porch.
func _step_loose_item(delta: float) -> void:
	var it := current_req
	if it.is_carried or it.is_on_table:
		_loose_time = 0.0
		return
	_loose_time += delta
	var at := it.global_position
	if at.y < 0.25 and Vector2(at.x - mud_puddle_pos.x, at.z - mud_puddle_pos.z).length() < mud_puddle_radius:
		it.ruin_in_mud()
	elif goal_place() == StoryChapters.CHILI_TABLE and Vector2(at.x - TABLE_DROP.x, at.z - TABLE_DROP.z).length() < 1.9 and at.y < goal_position().y + 0.7:
		_on_payload_landed(it, false, StoryChapters.CHILI_TABLE)
	elif _loose_time > LOOSE_SECONDS or at.y < -5.0:
		_loose_time = 0.0
		it.respawn_to_table()
		toast_requested.emit("That missed. There is another one on the porch table.", true)

func _drone_pos() -> Vector3:
	return drone.global_position if drone.is_inside_tree() else drone.position

func _step_porch_sweep(delta: float) -> void:
	if not bool(active_challenge_params.get("porch_sweep_enabled", false)):
		return
	var susp_per_s := float(active_challenge_params.get("porch_sweep_suspicion_per_s", 0.0))
	if susp_per_s <= 0.0:
		return
	var deg_s := float(active_challenge_params.get("porch_sweep_deg_s", 48.0))
	_porch_sweep_angle_deg = fposmod(_porch_sweep_angle_deg + deg_s * delta, 360.0)
	if drone == null:
		return
	var dpos := _drone_pos()
	var porch_origin := Vector2(0.0, -3.5)
	var to_drone := Vector2(dpos.x - porch_origin.x, dpos.z - porch_origin.y)
	var dist := to_drone.length()
	if dist > 26.0 or dpos.y < BigDave.HIDDEN_BELOW_M:
		return
	var beam_rad := deg_to_rad(_porch_sweep_angle_deg)
	var beam_dir := Vector2(sin(beam_rad), -cos(beam_rad))
	if absf(rad_to_deg(to_drone.angle_to(beam_dir))) <= 18.0:
		panic_pct = minf(100.0, panic_pct + susp_per_s * delta)

func _step_sighting(delta: float) -> void:
	var challenge_watch := is_daily_challenge or is_endless_mode
	if (not challenge_watch and not throne.chapter["dave_watches"]) or world == null: return
	var dave := world.get_dave()
	if dave == null: return
	var dpos := _drone_pos()
	_seen_now = dave.can_see(dpos)
	if not _seen_now:
		_unseen_for += delta
		if is_story_mode:
			var horiz := Vector2(drone.global_position.x - dave.global_position.x, drone.global_position.z - dave.global_position.z).length()
			if horiz <= 5.0 and drone.global_position.y - dave.global_position.y < BigDave.HIDDEN_BELOW_M:
				_low_pass_near_dave_s += delta
				_low_pass_max_s = maxf(_low_pass_max_s, _low_pass_near_dave_s)
				if not _low_pass_awarded and _low_pass_max_s >= 3.0:
					_low_pass_awarded = true
					_evaluate_and_toast_achievements(false, true)
			else:
				_low_pass_near_dave_s = 0.0
			_dave_bark_cd -= delta
			if _dave_bark_cd <= 0.0:
				_dave_bark_cd = randf_range(16.0, 24.0)
				var grill_dist := dave.global_position.distance_to(world.get_grill_position())
				var pool_key := "grill_idle" if grill_dist < 3.5 else "patrol"
				var pool: Array = StoryChapters.BIG_DAVE_BARKS.get(pool_key, [])
				if not pool.is_empty():
					toast_requested.emit(str(pool[randi() % pool.size()]), false)
		return
	_low_pass_near_dave_s = 0.0
	var forget_s := float(active_challenge_params.get("forget_seconds", FORGET_SECONDS))
	if _unseen_for >= forget_s:
		_drone_sightings += 1
		_sightings_in_leg += 1
		if sfx != null and haptics != null:
			_alert_buzz()
		if is_story_mode:
			throne.times_seen += 1
			throne.add_inlaw_suspicion(SIGHTING)
			var spot_pool: Array = StoryChapters.BIG_DAVE_BARKS.get("drone_spotted", [])
			if not spot_pool.is_empty():
				toast_requested.emit(str(spot_pool[randi() % spot_pool.size()]), true)
			_dave_bark_cd = 14.0
		else:
			panic_pct = minf(100.0, panic_pct + SIGHTING * 0.5)
	_unseen_for = 0.0
	var sighting_mult := float(active_challenge_params.get("sighting_per_second_mult", 1.0))
	if is_story_mode:
		throne.add_inlaw_suspicion(SIGHTING_PER_SECOND * sighting_mult * delta)
	else:
		panic_pct = minf(100.0, panic_pct + SIGHTING_PER_SECOND * sighting_mult * 0.25 * delta)

func _check_tricks() -> void:
	var p := drone.global_position
	var speed := drone.linear_velocity.length()
	if absf(p.z + 19.0) < 1.6 and absf(p.x) < 7.2 and p.y < 3.05 and speed > 3.5: _trick("line")
	if Vector2(p.x + 10.0, p.z + 22.0).length() < 3.8 and p.y > 2.9 and p.y < 5.2 and speed > 4.2: _trick("roof")
	if p.z < -8.0 and p.z > -35.0 and p.y < 1.85 and speed > 7.8: _trick("low")
	if Vector2(p.x - 9.5, p.z + 26.5).length() < 4.4 and p.y > 2.2 and p.y < 7.8 and speed > 4.5: _trick("mill")
	if world == null: return
	if p.distance_to(world.get_hawk_position()) < 4.8 and speed > 4.0: _trick("hawk")
	if p.distance_to(world.get_grill_position()) < 2.9: _trick("grill")
	if p.distance_to(world.get_dad_position() + Vector3(0.0, 1.4, 0.0)) < 2.8: _trick("dad")
	if world.check_gnome_bonk(p, drone.linear_velocity): _trick("gnome")

func _trick(id: String) -> void:
	if _tricks_done.has(id): return
	_tricks_done[id] = true
	var t: Array = TRICKS[id]
	var trick_pts := int(round(float(t[1]) * float(active_challenge_params.get("tricks_points_mult", 1.0))))
	if is_rush_mode: score += trick_pts
	if id == "gnome": audio.play_gnome_clatter()
	else: sfx.play_stunt()
	haptics.pulse_stunt()
	if is_rush_mode or t[2] > 0.0:
		stunt_triggered.emit(t[0], "+%d" % trick_pts, UiLook.GOLD)
	if is_story_mode and t[2] > 0.0:
		throne.add_inlaw_suspicion(t[2])
	elif is_rush_mode and _stunt_chatter_cd <= 0.0:
		_stunt_chatter_cd = 4.5
		current_quote = STUNT_REACT_QUOTES[randi() % STUNT_REACT_QUOTES.size()]

func _tip() -> String:
	if is_rush_mode: return "%d points%s" % [score, "   ×%d" % streak if streak > 1 else ""]
	var timer_fmt := "Judging in %s. " if throne.chapter.get("id", "") == "chili" else "Time left: %s. "
	var before := timer_fmt % StoryChapters.clock(ceilf(errand_left)) if errand_left > 0.0 else ""
	if _seen_now: return before + TIP_SEEN
	var it := drone.carried_item
	if it != null:
		if drone.is_target_locked: return before + ("You're over it. Press Drop." if hud.touch else DROP_HINT)
		if it.is_spillable and it.integrity < 99.0: return "Coffee left: %d%%. Fly level." % int(it.integrity)
		if it.is_water_sensitive and weather_idx == 1: return "Still dry: %d%%. Hurry." % int(it.integrity)
	if throne.chapter["dave_watches"]: return before + TIP_WATCHED
	if it == null: return "Fly low over the table and it hooks on."
	if it.is_spillable: return "Fly level or it spills."
	return "Follow the trail to the outhouse. Mind the mud."

func _challenge_hud_summary() -> String:
	if is_daily_challenge:
		var names := PackedStringArray()
		for c in active_daily_cards:
			names.append(str(c.get("title", c.get("name", c.get("id", "")))))
		var mult := float(active_challenge_params.get("daily_score_mult", 1.0))
		var head := "Daily · ×%.2f" % mult
		return "%s\n%s" % [head, " · ".join(names)] if not names.is_empty() else head
	if is_endless_mode:
		return "Endless · Wave %d · Streak ×%d (best ×%d)" % [endless_wave, streak, endless_best_streak]
	return ""

func _emit_state() -> void:
	var state := {"phase": phase, "rush": is_rush_mode}
	if phase == "flying":
		var carrying := drone.carried_item != null
		var e := throne.errand()
		var goal := ""
		if is_story_mode: goal = e.get("goal" if carrying else "fetch", "")
		else: goal = ("Get the *%s* to the outhouse." if carrying else "Pick up the *%s* from the porch table.") % ITEM_NAMES[current_req.item_id]
		state.merge({"goal": goal, "goal_pos": goal_position() if carrying else current_req.global_position, "tip": _tip(), "challenge_summary": _challenge_hud_summary(), "alert": _seen_now,
			"battery": drone.battery_pct, "rush_time": rush_time_left})
	if phase == "outhouse":
		state.merge({"relief": throne.relief_pct, "strain": throne.strain_pct, "pushing": throne.is_straining, "waiting": throne.waiting_for_supply,
			"cause": str(throne.chapter.get("cause", "")), "brace_ready": throne.brace_ready(),
			"why": throne.errand().get("why", ""), "knock": throne.door_knock_active, "knock_quote": throne.door_knock_quote,
			"knock_left": throne.door_knock_timer / ThroneRoomController.KNOCK_SECONDS, "text": throne.text_alert_active, "text_from": throne.text["from"],
			"text_body": throne.text["body"], "text_left": throne.text_alert_timer / ThroneRoomController.TEXT_SECONDS, "replies": throne.text["replies"]})
	state.merge({"dignity": throne.composure_pct, "suspicion": throne.inlaw_suspicion_pct})
	hud_updated.emit(state)

# ---- what happens to the cargo --------------------------------------------------------------------------------

func _on_payload_landed(item: PayloadItem, through_moon: bool, where: String) -> void:
	if phase != "flying" or item != current_req or item.is_on_table: return
	if where != goal_place():
		item.respawn_to_table()
		toast_requested.emit("Wrong place. It goes on the picnic table.", true)
		return
	# The physics engine is still reporting this very touch.
	item.respawn_to_table.call_deferred()
	_loose_time = 0.0
	sfx.play_delivery(through_moon)
	haptics.pulse_delivery(through_moon)
	if where == StoryChapters.OUTHOUSE:
		outhouse.flash_delivery_lantern(through_moon)
		if world != null: world.spawn_delivery_burst(through_moon)
	if is_story_mode:
		if where == StoryChapters.CHILI_TABLE:
			_chili_swapped = true
			_chili_remaining_s = maxf(_chili_remaining_s, errand_left)
			_evaluate_and_toast_achievements(false, true)
		phase = "outhouse"
		errand_left = 0.0
		_seen_now = false
		_land()
		drone.reset_to_pad.call_deferred()
		throne.on_supply_delivered(through_moon)
		return
	var base_pts := 300 + int((100.0 - panic_pct) * 5.0) + int(item.integrity * 2.0) + (200 if _run_timer < 11.0 else 0)
	var points: int
	var time_bonus: float
	if not active_challenge_params.is_empty():
		var elapsed_since_prev := (_rush_elapsed_s - _last_delivery_elapsed_s) if _last_delivery_elapsed_s >= 0.0 else -1.0
		var eval := DailyChallengeDirector.evaluate_delivery_scoring(
			active_challenge_params, base_pts, through_moon, streak, elapsed_since_prev, _sightings_in_leg, _tricks_done.size()
		)
		points = int(eval["points"])
		time_bonus = float(eval["time_bonus_s"])
		streak = int(eval["next_streak"])
	else:
		points = base_pts * (2 if through_moon else 1) * streak
		time_bonus = float(DailyChallengeDirector.endless_wave_params(deliveries, through_moon)["delivery_time_bonus"]) if is_endless_mode else (14.0 if through_moon else 8.0)
		streak = mini(5, streak + 1)
	score += points
	deliveries += 1
	endless_best_streak = maxi(endless_best_streak, streak)
	_last_delivery_elapsed_s = _rush_elapsed_s
	_sightings_in_leg = 0
	rush_time_left += time_bonus
	if through_moon: rush_bullseyes += 1
	drone.battery_pct = minf(100.0, drone.battery_pct + 25.0)
	upgrades.record_delivery(score, streak, _run_timer)
	stunt_triggered.emit("Through the moon!" if through_moon else "Delivered.", "+%d" % points, UiLook.GOLD)
	if deliveries == 3: _apply_weather(1)
	elif deliveries == 5: _apply_weather(2)
	_pick_next_request.call_deferred()

func _on_item_ruined(item: PayloadItem, reason: String) -> void:
	if phase != "flying": return
	streak = 1
	_alert_buzz()
	if drone.carried_item == item:
		drone.lose_cargo()
	toast_requested.emit(MUD_RUIN_QUOTES[randi() % MUD_RUIN_QUOTES.size()] if reason.contains("mud") else reason, true)

func _on_battery_depleted() -> void:
	if phase != "flying": return
	if is_endless_mode or is_daily_challenge:
		streak = 1
	drone.battery_pct = 60.0
	drone.reset_to_pad()
	toast_requested.emit("The battery died. I walked it back to its pad.", true)
	if is_story_mode: throne.lose_dignity(15.0)

func _sync_upgrades_to_drone(u: Dictionary) -> void:
	drone.upgrade_lipo_6s = bool(u.get("lipo_6s", false))
	drone.upgrade_waterproof = bool(u.get("waterproof", false))
	drone.upgrade_gyro_winch = bool(u.get("gyro_winch", false))
	drone.upgrade_crossfire = bool(u.get("crossfire_rx", false))

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	match event.keycode:
		KEY_F, KEY_ENTER: launch_drone_from_throne()
		KEY_K: throne.kick_door_shut()
		KEY_1, KEY_T: throne.send_reply(0)
		KEY_2, KEY_Y: throne.send_reply(1)
		KEY_R: send_home()

func _apply_weather(idx: int) -> void:
	weather_idx = idx
	_wind_base = [1.0, 2.8, 1.4][idx]
	drone.is_raining = idx == 1
	WeatherLook.apply(world_env.environment, sun, idx)
