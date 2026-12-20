extends Node
class_name MissionDirector

## Orchestrates the Dual-Phase "Captain's Log" Loop:
## - Phase 1 (Throne Room): Inside the outhouse managing Relief vs Strain & Composure
## - Phase 2 (Drone Rescue): Launch from the cabin porch to airlift urgent supplies
## - Plus 90s Captain's Rush arcade mode, stunts, mud hazards, and dynamic PNW weather

signal hud_updated(state: Dictionary)
signal toast_requested(message: String, is_alert: bool)
signal stunt_triggered(title: String, pts_text: String, accent: Color)
signal rush_completed(summary: Dictionary)
signal captain_log_completed(entry: Dictionary)

const REQUEST_QUOTES := {
	"tp": [
		"\"Empty cardboard tube. Send a roll of 2-Ply ASAP!\"",
		"\"Code White! Drop the TP — do NOT dunk it in the mud!\"",
		"\"Two squares left. Repeat: TWO SQUARES LEFT!\""
	],
	"plunger": [
		"\"Don't ask questions. Airlift the heavy red plunger NOW.\"",
		"\"Defcon 2 clog in here. Need mechanical backup!\""
	],
	"phone": [
		"\"Phone hit 1% mid-scroll! Fly me the power bank!\"",
		"\"Screen's not insured — smooth drop with the charger!\""
	],
	"spray": [
		"\"A horsefly the size of a Buick got in. Send bug spray!\"",
		"\"Mosquitoes formed a union in here. Need DEET!\""
	],
	"coffee": [
		"\"System stalled out... fly me hot coffee and keep it LEVEL!\"",
		"\"Need caffeine propulsion — no barrel rolls!\""
	]
}

const PANIC_45_QUOTES: Array[String] = [
	"\"ETA check?! I can hear the props—hurry!\"",
	"\"Clock is ticking out here, Captain!\""
]

const PANIC_75_QUOTES: Array[String] = [
	"\"CRITICAL! My legs have gone completely numb!\"",
	"\"PUNCH BOOST! Drop it NOW before I lose it!\""
]

const PANIC_90_QUOTES: Array[String] = [
	"\"MAYDAY! TEN SECONDS TO TOTAL CATASTROPHE!\"",
	"\"THROUGH THE MOON VENT — RIGHT NOW!\""
]

const STUNT_REACT_QUOTES: Array[String] = [
	"\"Are you doing TRICKS out there?! I'm fighting for my life!\"",
	"\"Great drone footage — terrible customer service!\""
]

const MUD_RUIN_QUOTES: Array[String] = [
	"\"NO! NOT THE MUD PUDDLE! Grab a fresh one off the table!\"",
	"\"You dunked it?! I don't have time for a rinse cycle!\""
]

const BULLSEYE_PRAISE: Array[String] = [
	"\"Right through the crescent vent! Absolute legend.\"",
	"\"Surgical drop! Put that in the Captain's Log.\""
]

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

var items: Array[PayloadItem] = []
var current_req: PayloadItem = null
var current_quote: String = ""
var round_num: int = 1
var score: int = 0
var deliveries: int = 0
var streak: int = 1
var panic_pct: float = 8.0
var weather_idx: int = 0
var _wind_timer: float = 0.0
var _wind_target: Vector3 = Vector3(0.8, 0.0, 0.25)
var upgrades: UpgradeManager
var _upgrade_menu_open: bool = false
var _run_timer: float = 0.0
var _trick_under_line: bool = false
var _trick_roof_skim: bool = false
var _trick_low_razor: bool = false
var _trick_windmill: bool = false
var _trick_hawk: bool = false
var _trick_grill: bool = false
var _trick_dad: bool = false
var is_rush_mode: bool = false
var is_story_mode: bool = true
var rush_time_left: float = 90.0
var rush_deliveries: int = 0
var rush_bullseyes: int = 0
var _rush_finished: bool = false
var _run_bonus_pts: int = 0
var _panic_stage: int = 0
var _stunt_chatter_cd: float = 0.0
var sfx: SfxSynth
var haptics: HapticsFeedback
var audio: AudioManager
var _beacon: MeshInstance3D
var _beacon_mat: StandardMaterial3D

func _ready() -> void:
	drone = get_node(drone_path) as DroneController
	outhouse = get_node(outhouse_path) as OuthouseZone
	hud = get_node(hud_path) as FPVHud
	world_env = get_node(world_env_path) as WorldEnvironment
	sun = get_node(sun_path) as DirectionalLight3D

	for n in get_tree().get_nodes_in_group("payload_items"):
		if n is PayloadItem:
			items.append(n)
			n.ruined.connect(_on_item_ruined)

	outhouse.payload_delivered.connect(_on_payload_delivered)
	drone.battery_depleted.connect(_on_battery_depleted)
	drone.drop_target_locked.connect(func() -> void:
		if sfx != null: sfx.play_target_lock()
		if haptics != null: haptics.pulse_lock())
	hud_updated.connect(hud.update_telemetry)
	toast_requested.connect(hud.show_toast)
	stunt_triggered.connect(hud.show_stunt_popup)
	rush_completed.connect(hud.show_rush_debrief)
	captain_log_completed.connect(hud.show_captain_log_debrief)

	sfx = SfxSynth.new()
	sfx.name = "SfxSynth"
	add_child(sfx)

	haptics = HapticsFeedback.new()
	haptics.name = "HapticsFeedback"
	add_child(haptics)

	audio = AudioManager.new()
	audio.name = "AudioManager"
	add_child(audio)
	call_deferred("_start_grill_sizzle")

	upgrades = UpgradeManager.new()
	upgrades.name = "UpgradeManager"
	add_child(upgrades)
	upgrades.upgrades_changed.connect(_sync_upgrades_to_drone)
	_sync_upgrades_to_drone(upgrades.unlocked)

	# Spawn Inside-the-Outhouse Throne Room Controller
	throne = ThroneRoomController.new()
	throne.name = "ThroneRoomController"
	get_parent().call_deferred("add_child", throne)
	throne.crisis_triggered.connect(_on_throne_crisis)
	throne.strain_redlined.connect(_on_throne_redline)
	throne.session_completed.connect(_on_throne_session_completed)
	throne.door_kicked.connect(_on_door_kicked)
	throne.excuse_sent.connect(_on_excuse_sent)
	throne.text_received.connect(func() -> void:
		if audio != null: audio.play_text_chime())
	throne.inlaw_alert.connect(func(msg: String) -> void:
		if sfx != null: sfx.play_alert()
		if haptics != null: haptics.pulse_alert()
		toast_requested.emit(msg, true))

	_build_objective_beacon()
	_apply_weather(0)
	_pick_next_request()

func _start_grill_sizzle() -> void:
	var wb := get_node_or_null("../HomesteadWorldBuilder") as HomesteadWorldBuilder
	if wb != null and audio != null:
		audio.start_grill_sizzle(wb.get_grill_position() + Vector3(0.0, 0.2, 0.0), wb)

func _build_objective_beacon() -> void:
	_beacon = MeshInstance3D.new()
	_beacon.name = "ObjectiveBeacon"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.55
	cyl.height = 14.0
	cyl.radial_segments = 16
	_beacon.mesh = cyl
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(0.28, 1.0, 0.66, 0.22)
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(0.28, 1.0, 0.66)
	_beacon_mat.emission_energy_multiplier = 2.0
	_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beacon.material_override = _beacon_mat
	get_parent().call_deferred("add_child", _beacon)

func start_story_session(meal_idx: int) -> void:
	is_story_mode = true
	is_rush_mode = false
	_rush_finished = false
	score = 0
	deliveries = 0
	round_num = 1
	streak = 1
	panic_pct = 8.0
	_panic_stage = 0
	_run_timer = 0.0
	if drone != null:
		drone.battery_pct = 100.0
		drone.reset_to_pad()
	for it: PayloadItem in items:
		it.respawn_to_table()
	_apply_weather(0)
	if throne != null:
		throne.start_session(meal_idx)

func start_mode(rush: bool) -> void:
	is_story_mode = false
	is_rush_mode = rush
	rush_time_left = 90.0
	rush_deliveries = 0
	rush_bullseyes = 0
	_rush_finished = false
	score = 0
	deliveries = 0
	round_num = 1
	streak = 1
	panic_pct = 8.0
	_panic_stage = 0
	_run_timer = 0.0
	if throne != null:
		throne.exit_to_drone_view()
	if drone != null:
		drone.battery_pct = 100.0
		drone.reset_to_pad()
		drone._apply_camera_mode()
	for it: PayloadItem in items:
		it.respawn_to_table()
	_apply_weather(0)
	_pick_next_request()
	if is_rush_mode:
		toast_requested.emit("90s CAPTAIN'S RUSH! Deliveries +8s · Bullseyes +14s!", false)

func launch_drone_from_throne() -> void:
	if throne == null or drone == null:
		return
	throne.exit_to_drone_view()
	drone.reset_to_pad()
	drone._apply_camera_mode()
	if not drone.is_mobile_device:
		drone._set_mouse_capture(true)
	if sfx != null:
		sfx.play_radio_squelch()
	toast_requested.emit("DRONE LAUNCHED — Airlift %s to the Outhouse!" % current_req.display_name, false)

func _on_throne_crisis(_milestone_idx: int) -> void:
	_pick_next_request()
	if sfx != null:
		sfx.play_alert()
	if haptics != null:
		haptics.pulse_alert()

func _on_throne_redline() -> void:
	if sfx != null:
		sfx.play_alert()
	if haptics != null:
		haptics.pulse_alert()
	toast_requested.emit("OVER-STRAINED! Breathe to cool down before pushing!", true)

func _on_door_kicked(bonus_pts: int) -> void:
	score += bonus_pts
	if audio != null: audio.play_door_thud()
	if haptics != null: haptics.pulse_stunt()
	stunt_triggered.emit("DOOR KICKED SHUT! \"JUST A SEC!\"", "+%d COVER" % bonus_pts, Color(0.32, 1.0, 0.68))

func _on_excuse_sent(bonus_pts: int, excuse_text: String) -> void:
	score += bonus_pts
	if sfx != null: sfx.play_pickup()
	if haptics != null: haptics.pulse_hook()
	stunt_triggered.emit("SENT: \"%s\"" % excuse_text, "+%d COVER" % bonus_pts, Color(0.36, 0.88, 1.0))

func _on_throne_session_completed(entry: Dictionary) -> void:
	var meal_mult: float = float(entry.get("mult", 1.0))
	var bonus: int = int(round(500.0 * meal_mult + float(entry.get("composure", 100)) * 4.0))
	score += bonus
	entry["total_score"] = score
	entry["bonus"] = bonus
	if upgrades != null:
		upgrades.record_delivery(score, streak, _run_timer)
	if audio != null:
		audio.play_flush_fanfare()
	elif sfx != null:
		sfx.play_delivery(true)
	if haptics != null:
		haptics.pulse_delivery(true)
	captain_log_completed.emit(entry)

func _sync_upgrades_to_drone(u: Dictionary) -> void:
	if drone == null:
		return
	drone.upgrade_lipo_6s = bool(u.get("lipo_6s", false))
	drone.upgrade_waterproof = bool(u.get("waterproof", false))
	drone.upgrade_gyro_winch = bool(u.get("gyro_winch", false))
	drone.upgrade_crossfire = bool(u.get("crossfire_rx", false))
	if hud != null:
		hud.refresh_upgrade_panel(upgrades, score, _upgrade_menu_open)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cycle_weather"):
		_apply_weather((weather_idx + 1) % 3)
	if event is InputEventKey and event.pressed and not event.echo:
		if throne != null and throne.is_active:
			if throne.waiting_for_supply and (event.keycode == KEY_F or event.keycode == KEY_ENTER):
				launch_drone_from_throne()
				return
			if throne.door_knock_active and (event.keycode == KEY_K or event.keycode == KEY_D):
				throne.kick_door_shut()
				return
			if throne.text_alert_active and event.keycode == KEY_T:
				throne.send_excuse_reply()
				return
		if event.keycode == KEY_R and (throne == null or not throne.is_active):
			if drone != null:
				if drone.carried_item != null:
					var ci: PayloadItem = drone.carried_item
					drone.release_cargo()
					ci.respawn_to_table()
				drone.reset_to_pad()
				toast_requested.emit("RESET TO PORCH CHARGING PAD", false)
		elif event.keycode == KEY_U:
			_upgrade_menu_open = not _upgrade_menu_open
			if hud != null:
				hud.refresh_upgrade_panel(upgrades, score, _upgrade_menu_open)
		elif _upgrade_menu_open and event.keycode in [KEY_1, KEY_2, KEY_3, KEY_4]:
			var idx := int(event.keycode - KEY_1)
			var res := upgrades.try_purchase(idx, score)
			if res.get("ok", false):
				score -= int(res.get("cost", 0))
				toast_requested.emit(str(res.get("msg", "")), false)
			else:
				toast_requested.emit(str(res.get("msg", "")), true)
			if hud != null:
				hud.refresh_upgrade_panel(upgrades, score, _upgrade_menu_open)

func _physics_process(delta: float) -> void:
	if current_req == null or drone == null:
		return

	var in_throne: bool = (throne != null and throne.is_active)

	# Dynamic wind gusts
	_wind_timer -= delta
	if _wind_timer <= 0.0:
		_wind_timer = randf_range(3.5, 7.0)
		var ang := randf() * TAU
		var base := 1.0 if weather_idx == 0 else (2.8 if weather_idx == 1 else 1.4)
		var mag := base * randf_range(0.55, 1.35)
		_wind_target = Vector3(cos(ang) * mag, 0.0, sin(ang) * mag)
	drone.wind_vector = drone.wind_vector.lerp(_wind_target, delta * 0.7)

	if not in_throne:
		# Auto-hook requested item on low flyby over the supply table
		if drone.carried_item == null and current_req.is_on_table:
			var horiz := Vector2(drone.global_position.x - current_req.global_position.x, drone.global_position.z - current_req.global_position.z).length()
			var vert := drone.global_position.y - current_req.global_position.y
			if horiz < drone.auto_hook_radius and vert > -0.4 and vert < 2.4:
				drone.hook_item(current_req)
				_run_timer = 0.0
				_trick_under_line = false
				_trick_roof_skim = false
				_trick_low_razor = false
				_trick_windmill = false
				_trick_hawk = false
				_trick_grill = false
				_trick_dad = false
				_run_bonus_pts = 0
				if audio != null: audio.play_tp_snap()
				elif sfx != null: sfx.play_pickup()
				if haptics != null: haptics.pulse_hook()
				toast_requested.emit("HOOKED %s! Deliver to the Outhouse!" % current_req.display_name.to_upper(), false)

		if _stunt_chatter_cd > 0.0:
			_stunt_chatter_cd -= delta

		if drone.carried_item != null:
			_run_timer += delta
			var dp: Vector3 = drone.global_position
			var spd: float = drone.linear_velocity.length()
			var landed_stunt: bool = false
			if not _trick_under_line and absf(dp.z + 19.0) < 1.6 and absf(dp.x) < 7.2 and dp.y < 3.05 and spd > 3.5:
				_trick_under_line = true; _run_bonus_pts += 150; score += 150; landed_stunt = true
				if sfx != null: sfx.play_stunt()
				stunt_triggered.emit("UNDER THE CLOTHESLINE", "+150 STYLE", Color(0.28, 0.96, 1.0))
			if not _trick_roof_skim and Vector2(dp.x + 10.0, dp.z + 22.0).length() < 3.8 and dp.y > 2.9 and dp.y < 5.2 and spd > 4.2:
				_trick_roof_skim = true; _run_bonus_pts += 150; score += 150; landed_stunt = true
				if sfx != null: sfx.play_stunt()
				stunt_triggered.emit("SHED ROOF SKIM", "+150 STYLE", Color(1.0, 0.78, 0.28))
			if not _trick_low_razor and dp.z < -8.0 and dp.z > -35.0 and dp.y < 1.85 and spd > 7.8:
				_trick_low_razor = true; _run_bonus_pts += 120; score += 120; landed_stunt = true
				if sfx != null: sfx.play_stunt()
				stunt_triggered.emit("LOW-ALTITUDE RAZOR", "+120 STYLE", Color(0.38, 1.0, 0.68))
			if not _trick_windmill and Vector2(dp.x - 9.5, dp.z + 26.5).length() < 4.4 and dp.y > 2.2 and dp.y < 7.8 and spd > 4.5:
				_trick_windmill = true; _run_bonus_pts += 200; score += 200; landed_stunt = true
				if sfx != null: sfx.play_stunt()
				stunt_triggered.emit("WINDMILL SLALOM", "+200 STYLE", Color(1.0, 0.56, 0.92))
			var wb_h := get_node_or_null("../HomesteadWorldBuilder") as HomesteadWorldBuilder
			if wb_h != null:
				if not _trick_hawk and dp.distance_to(wb_h.get_hawk_position()) < 4.8 and spd > 4.0:
					_trick_hawk = true; _run_bonus_pts += 250; score += 250; landed_stunt = true
					if sfx != null: sfx.play_stunt()
					stunt_triggered.emit("HAWK ESCORT", "+250 STYLE", Color(1.0, 0.86, 0.34))
				if wb_h.check_gnome_bonk(dp, drone.linear_velocity):
					_run_bonus_pts += 200; score += 200; landed_stunt = true
					if throne != null: throne.add_inlaw_suspicion(12.0)
					if audio != null: audio.play_gnome_clatter()
					elif sfx != null: sfx.play_stunt()
					stunt_triggered.emit("PRIZED GNOME LAUNCHED!", "+200 CHAOS · SUSPICION +12%", Color(1.0, 0.42, 0.32))
				if not _trick_grill and dp.distance_to(wb_h.get_grill_position()) < 2.9:
					_trick_grill = true; _run_bonus_pts += 250; score += 250; landed_stunt = true
					if throne != null: throne.add_inlaw_suspicion(16.0)
					if sfx != null: sfx.play_stunt()
					stunt_triggered.emit("SMOKER ASH BLAST! BIG DAVE'S FURIOUS!", "+250 CHAOS · SUSPICION +16%", Color(1.0, 0.56, 0.18))
				if not _trick_dad and dp.distance_to(wb_h.get_dad_position() + Vector3(0.0, 1.4, 0.0)) < 2.8:
					_trick_dad = true; _run_bonus_pts += 180; score += 180; landed_stunt = true
					if throne != null: throne.add_inlaw_suspicion(14.0)
					if sfx != null: sfx.play_stunt()
					stunt_triggered.emit("BUZZED DAD-IN-LAW!", "+180 CHAOS · SUSPICION +14%", Color(1.0, 0.78, 0.24))
			if landed_stunt and haptics != null:
				haptics.pulse_stunt()
			if landed_stunt and _stunt_chatter_cd <= 0.0:
				current_quote = STUNT_REACT_QUOTES[randi() % STUNT_REACT_QUOTES.size()]
				_stunt_chatter_cd = 4.5

		for it in items:
			if not it.is_carried and not it.is_on_table and it.global_position.y < 0.25:
				var d_mud := Vector2(it.global_position.x - mud_puddle_pos.x, it.global_position.z - mud_puddle_pos.z).length()
				if d_mud < mud_puddle_radius:
					it.ruin_in_mud()

		if is_rush_mode and not _rush_finished:
			rush_time_left = maxf(0.0, rush_time_left - delta)
			if rush_time_left <= 0.0:
				_rush_finished = true
				var is_best: bool = false
				if upgrades != null:
					is_best = upgrades.record_rush_finish(score, rush_deliveries)
				if sfx != null: sfx.play_delivery(true)
				if haptics != null: haptics.pulse_delivery(true)
				rush_completed.emit({
					"score": score, "deliveries": rush_deliveries, "bullseyes": rush_bullseyes,
					"is_new_best": is_best, "best_score": upgrades.best_rush_score if upgrades != null else score
				})
				return

		var panic_rate: float = minf(1.8, 0.72 + float(round_num - 1) * 0.12)
		panic_pct = minf(100.0, panic_pct + panic_rate * delta)
		outhouse.panic_level = panic_pct
		if _panic_stage == 0 and panic_pct >= 45.0:
			_panic_stage = 1; _push_radio_chatter(PANIC_45_QUOTES)
		elif _panic_stage == 1 and panic_pct >= 75.0:
			_panic_stage = 2; _push_radio_chatter(PANIC_75_QUOTES)
		elif _panic_stage == 2 and panic_pct >= 90.0:
			_panic_stage = 3; _push_radio_chatter(PANIC_90_QUOTES)
		if panic_pct >= 100.0:
			toast_requested.emit("OCCUPANT PANICKED! Hustle!", true)
			streak = 1; panic_pct = 20.0; _panic_stage = 0
			if throne != null:
				throne.composure_pct = maxf(0.0, throne.composure_pct - 15.0)

	var weather_names := ["GOLDEN HR", "RAINSTORM", "NIGHT RUN"]
	hud_updated.emit({
		"in_throne": in_throne,
		"throne_relief": throne.relief_pct if throne != null else 0.0,
		"throne_strain": throne.strain_pct if throne != null else 0.0,
		"throne_composure": throne.composure_pct if throne != null else 100.0,
		"throne_waiting": throne.waiting_for_supply if throne != null else false,
		"throne_next_ms": throne.get_next_milestone_pct() if throne != null else 100.0,
		"throne_meal": str(throne.get_current_meal().get("name", "")) if throne != null else "",
		"inlaw_suspicion": throne.inlaw_suspicion_pct if throne != null else 0.0,
		"door_knock_active": throne.door_knock_active if throne != null else false,
		"door_knock_quote": throne.door_knock_quote if throne != null else "",
		"door_knock_timer": throne.door_knock_timer if throne != null else 0.0,
		"text_alert_active": throne.text_alert_active if throne != null else false,
		"text_sender": throne.text_sender if throne != null else "",
		"text_body": throne.text_body if throne != null else "",
		"text_excuse": throne.text_excuse if throne != null else "",
		"alt": drone.agl_height,
		"spd": drone.linear_velocity.length(),
		"batt": drone.battery_pct,
		"rssi": drone.rssi_dbm,
		"score": score,
		"streak": streak,
		"mode": "ACRO" if drone.is_acro else "STAB",
		"weather": weather_names[weather_idx],
		"req_name": current_req.display_name,
		"req_weight": current_req.item_mass_kg,
		"req_quote": current_quote,
		"round": round_num,
		"panic": panic_pct,
		"carrying": drone.carried_item.display_name if drone.carried_item != null else "",
		"integrity": drone.carried_item.integrity if drone.carried_item != null else 100.0,
		"wind": drone.wind_vector.length(),
		"pitch": drone.pitch_rad,
		"roll": drone.roll_rad,
		"run_timer": _run_timer,
		"boosting": Input.is_action_pressed("turbo_boost"),
		"yaw": drone.yaw_rad,
		"perched": drone.is_perched,
		"rush_mode": is_rush_mode,
		"rush_time": rush_time_left,
		"target_locked": drone.is_target_locked,
		"cam_mode": drone.get_camera_mode_name(),
		"drone_pos": drone.global_position,
		"target_pos": (Vector3(0.0, 1.9, -38.5) if drone.carried_item != null else current_req.global_position)
	})

	if _beacon != null and _beacon.is_inside_tree():
		_beacon.visible = not in_throne
		if not in_throne:
			var is_carrying: bool = (drone.carried_item != null)
			var tgt_xz: Vector3 = Vector3(0.0, 7.0, -38.4) if is_carrying else Vector3(current_req.global_position.x, 8.0, current_req.global_position.z)
			_beacon.global_position = tgt_xz
			var bcol: Color = Color(1.0, 0.88, 0.22, 0.34) if (is_carrying and drone.is_target_locked) else (Color(1.0, 0.68, 0.20, 0.22) if is_carrying else Color(0.28, 1.0, 0.66, 0.22))
			_beacon_mat.albedo_color = bcol
			_beacon_mat.emission = Color(bcol.r, bcol.g, bcol.b)

func _push_radio_chatter(pool: Array[String]) -> void:
	if pool.is_empty(): return
	current_quote = pool[randi() % pool.size()]
	if sfx != null: sfx.play_radio_squelch()

func _pick_next_request() -> void:
	if items.is_empty(): return
	if round_num == 1:
		current_req = items[0]
	else:
		current_req = items[randi() % items.size()]
	panic_pct = 8.0
	_panic_stage = 0
	var quotes: Array = REQUEST_QUOTES.get(current_req.item_id, ["\"Need supplies out here ASAP!\""])
	current_quote = quotes[randi() % quotes.size()]

func _on_payload_delivered(item: PayloadItem, is_skill_shot: bool) -> void:
	if item != current_req:
		toast_requested.emit("Wrong item! They yelled for %s!" % current_req.display_name, true)
		item.respawn_to_table()
		return
	var express_bonus: int = 200 if (_run_timer > 0.5 and _run_timer < 11.0) else 0
	var base: int = 300 + int((100.0 - panic_pct) * 5.0) + int(item.integrity * 2.0) + express_bonus
	var pts: int = base * (2 if is_skill_shot else 1) * streak
	var grade: String = "S+" if (is_skill_shot or _run_bonus_pts >= 150) else ("A" if express_bonus > 0 else "B")
	score += pts
	deliveries += 1
	round_num += 1
	if is_rush_mode:
		rush_deliveries += 1
		if is_skill_shot: rush_bullseyes += 1
		var time_add: float = 14.0 if is_skill_shot else 8.0
		rush_time_left += time_add
		toast_requested.emit("+%ds RUSH TIME!" % int(time_add), false)
	streak = mini(5, streak + 1)
	drone.battery_pct = minf(100.0, drone.battery_pct + 25.0)
	item.respawn_to_table()
	var is_new_rec: bool = false
	if upgrades != null:
		is_new_rec = upgrades.record_delivery(score, streak, _run_timer)
		if hud != null and _upgrade_menu_open:
			hud.refresh_upgrade_panel(upgrades, score, true)
	if sfx != null: sfx.play_delivery(is_skill_shot)
	if haptics != null: haptics.pulse_delivery(is_skill_shot)
	if outhouse != null: outhouse.flash_delivery_lantern(is_skill_shot)
	var wb := get_node_or_null("../HomesteadWorldBuilder") as HomesteadWorldBuilder
	if wb != null: wb.spawn_delivery_burst(is_skill_shot)

	if is_skill_shot:
		stunt_triggered.emit("CRESCENT BULLSEYE 2×  [%s]" % grade, "+%d PTS" % pts, Color(1.0, 0.86, 0.24))
	else:
		stunt_triggered.emit("%s DELIVERED  [%s]" % [item.display_name.to_upper(), grade], "+%d PTS" % pts, Color(0.32, 1.0, 0.68))

	# In Story Mode, snap right back inside the Outhouse to keep pushing toward 100% Relief!
	if is_story_mode and throne != null:
		throne.on_supply_delivered(is_skill_shot)
		toast_requested.emit("CRISIS CLEARED! Back to the Throne Room — finish the Log!", false)
	else:
		if deliveries == 3 and weather_idx == 0: _apply_weather(1)
		elif deliveries == 5 and weather_idx == 1: _apply_weather(2)
		_pick_next_request()

func _on_item_ruined(_item: PayloadItem, reason: String) -> void:
	streak = 1
	current_quote = MUD_RUIN_QUOTES[randi() % MUD_RUIN_QUOTES.size()]
	if sfx != null: sfx.play_alert()
	if haptics != null: haptics.pulse_alert()
	toast_requested.emit(reason, true)

func _on_battery_depleted() -> void:
	toast_requested.emit("BATTERY DEPLETED! Returning drone to porch pad.", true)
	drone.battery_pct = 100.0
	drone.reset_to_pad()

func _apply_weather(idx: int) -> void:
	weather_idx = idx
	if drone != null:
		drone.is_raining = (idx == 1)
	if world_env == null or world_env.environment == null or sun == null:
		return
	var env := world_env.environment
	if idx == 0:
		sun.light_color = Color(1.0, 0.86, 0.64)
		sun.light_energy = 2.15
		env.tonemap_exposure = 1.14
		env.fog_light_color = Color(0.94, 0.78, 0.58)
		env.fog_density = 0.0055
	elif idx == 1:
		sun.light_color = Color(0.76, 0.84, 0.94)
		sun.light_energy = 1.15
		env.tonemap_exposure = 1.02
		env.fog_light_color = Color(0.58, 0.66, 0.74)
		env.fog_density = 0.012
	else:
		sun.light_color = Color(0.54, 0.68, 0.92)
		sun.light_energy = 0.52
		env.tonemap_exposure = 0.98
		env.fog_light_color = Color(0.14, 0.20, 0.30)
		env.fog_density = 0.010
