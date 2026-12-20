extends Node
class_name MissionDirector

## Orchestrates Outhouse Emergency Requests, Auto-Hook Flyby Pickup,
## Occupant Panic Meter, Scoring, Streaks, Mud Puddle Ruin, and Weather Transitions.

signal hud_updated(state: Dictionary)
signal toast_requested(message: String, is_alert: bool)
signal stunt_triggered(title: String, pts_text: String, accent: Color)
signal rush_completed(summary: Dictionary)

const REQUEST_QUOTES := {
	"tp": [
		"\"Uh... slight situation out here. Empty cardboard tube. Send a roll ASAP!\"",
		"\"Code White! Swoop in and drop it—do NOT dunk it in the mud puddle!\"",
		"\"Two squares left. Repeat: TWO SQUARES LEFT. Launch the bird!\""
	],
	"plunger": [
		"\"Don't ask questions. Just airlift the big red plunger right now.\"",
		"\"Level 4 mechanical backup in here. Need the heavy plunger!\""
	],
	"phone": [
		"\"Phone is at 1% and I'm trapped in here. Smooth landing—screen's not insured!\"",
		"\"Need my phone & charger brick! Don't smash it into the clothesline!\""
	],
	"spray": [
		"\"A horsefly the size of a Buick just got in the moon vent. Send DEET!\"",
		"\"Mosquitoes are forming a union in here. Airlift the bug spray!\""
	],
	"coffee": [
		"\"Going to be a while... fly me my hot coffee and keep it LEVEL!\"",
		"\"Morning ritual stalled. Need that ceramic mug—no barrel rolls!\""
	]
}

const PANIC_45_QUOTES: Array[String] = [
	"\"ETA check?! I can hear the props—don't tease me!\"",
	"\"Still waiting in here, Maverick. Punch the throttle!\"",
	"\"Clock is ticking out here. Let's pick up the pace!\""
]

const PANIC_75_QUOTES: Array[String] = [
	"\"CRITICAL SITUATION! My legs have gone completely numb!\"",
	"\"HOLD SHIFT! TURBO! I am begging you—SEND IT!\"",
	"\"Door latch is vibrating! Drop it NOW before I lose it!\""
]

const PANIC_90_QUOTES: Array[String] = [
	"\"MAYDAY! MAYDAY! TEN SECONDS TO TOTAL CATASTROPHE!\"",
	"\"THIS IS NOT A DRILL! THROUGH THE MOON VENT—NOW!\""
]

const STUNT_REACT_QUOTES: Array[String] = [
	"\"Are you doing TRICKS out there?! I am fighting for my life!\"",
	"\"Quit hot-dogging around the yard and drop the package!\"",
	"\"Great drone footage—terrible customer service. Move it!\""
]

const MUD_RUIN_QUOTES: Array[String] = [
	"\"NO! NOT THE MUD PUDDLE! Grab a fresh one off the table!\"",
	"\"You dunked it?! Do I look like I have time for a rinse cycle?!\""
]

const BULLSEYE_PRAISE: Array[String] = [
	"RADIO: \"Right through the crescent vent! You're an absolute legend.\"",
	"RADIO: \"Surgical drop! Put that one on the highlight reel.\""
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

var items: Array[PayloadItem] = []
var current_req: PayloadItem = null
var current_quote: String = ""
var round_num: int = 1
var score: int = 0
var deliveries: int = 0
var streak: int = 1
var panic_pct: float = 8.0
var weather_idx: int = 0 # 0 = Golden Hour, 1 = Rainstorm, 2 = Night Run
var _wind_timer: float = 0.0
var _wind_target: Vector3 = Vector3(1.1, 0.0, 0.3)
var upgrades: UpgradeManager
var _upgrade_menu_open: bool = false
var _run_timer: float = 0.0
var _trick_under_line: bool = false
var _trick_roof_skim: bool = false
var _trick_low_razor: bool = false
var _trick_windmill: bool = false
var _trick_hawk: bool = false
var is_rush_mode: bool = false
var rush_time_left: float = 90.0
var rush_deliveries: int = 0
var rush_bullseyes: int = 0
var _rush_finished: bool = false
var _run_bonus_pts: int = 0
var _panic_stage: int = 0
var _stunt_chatter_cd: float = 0.0
var sfx: SfxSynth
var haptics: HapticsFeedback
var _beacon: MeshInstance3D
var _beacon_mat: StandardMaterial3D

func _ready() -> void:
	drone = get_node(drone_path) as DroneController
	outhouse = get_node(outhouse_path) as OuthouseZone
	hud = get_node(hud_path) as FPVHud
	world_env = get_node(world_env_path) as WorldEnvironment
	sun = get_node(sun_path) as DirectionalLight3D

	# Collect all PayloadItem nodes in scene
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

	sfx = SfxSynth.new()
	sfx.name = "SfxSynth"
	add_child(sfx)

	haptics = HapticsFeedback.new()
	haptics.name = "HapticsFeedback"
	add_child(haptics)

	upgrades = UpgradeManager.new()
	upgrades.name = "UpgradeManager"
	add_child(upgrades)
	upgrades.upgrades_changed.connect(_sync_upgrades_to_drone)
	_sync_upgrades_to_drone(upgrades.unlocked)

	_build_objective_beacon()
	_apply_weather(0)
	_pick_next_request()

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

func start_mode(rush: bool) -> void:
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
	if drone != null:
		drone.battery_pct = 100.0
		drone.reset_to_pad()
	for it: PayloadItem in items:
		it.respawn_to_table()
	_apply_weather(0)
	_pick_next_request()
	if is_rush_mode:
		toast_requested.emit("90s CAPTAIN'S RUSH! Deliveries +8s · Bullseyes +14s!", false)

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
		if event.keycode == KEY_R:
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

	# Dynamic wind gusts
	_wind_timer -= delta
	if _wind_timer <= 0.0:
		_wind_timer = randf_range(3.5, 7.0)
		var ang := randf() * TAU
		var base := 1.4 if weather_idx == 0 else (3.6 if weather_idx == 1 else 1.9)
		var mag := base * randf_range(0.55, 1.4)
		_wind_target = Vector3(cos(ang) * mag, 0.0, sin(ang) * mag)
	drone.wind_vector = drone.wind_vector.lerp(_wind_target, delta * 0.7)

	# Auto-hook requested item on low flyby over the supply table
	if drone.carried_item == null and current_req.is_on_table:
		var horiz := Vector2(drone.global_position.x - current_req.global_position.x, drone.global_position.z - current_req.global_position.z).length()
		var vert := drone.global_position.y - current_req.global_position.y
		if horiz < drone.auto_hook_radius and vert > -0.4 and vert < 2.2:
			drone.hook_item(current_req)
			_run_timer = 0.0
			_trick_under_line = false
			_trick_roof_skim = false
			_trick_low_razor = false
			_trick_windmill = false
			_trick_hawk = false
			_run_bonus_pts = 0
			if sfx != null:
				sfx.play_pickup()
			if haptics != null:
				haptics.pulse_hook()
			toast_requested.emit("HOOKED %s! Buzz the windmill, shed, or clothesline for style!" % current_req.display_name.to_upper(), false)

	if _stunt_chatter_cd > 0.0:
		_stunt_chatter_cd -= delta

	# Live aerial stunt & risk-reward trick tracking while carrying cargo
	if drone.carried_item != null:
		_run_timer += delta
		var dp: Vector3 = drone.global_position
		var spd: float = drone.linear_velocity.length()
		var landed_stunt: bool = false
		if not _trick_under_line and absf(dp.z + 19.0) < 1.6 and absf(dp.x) < 7.2 and dp.y < 3.05 and spd > 4.0:
			_trick_under_line = true
			_run_bonus_pts += 150
			score += 150
			landed_stunt = true
			if sfx != null: sfx.play_stunt()
			stunt_triggered.emit("UNDER THE CLOTHESLINE", "+150 STYLE", Color(0.28, 0.96, 1.0))
		if not _trick_roof_skim and Vector2(dp.x + 10.0, dp.z + 22.0).length() < 3.8 and dp.y > 2.9 and dp.y < 5.2 and spd > 5.0:
			_trick_roof_skim = true
			_run_bonus_pts += 150
			score += 150
			landed_stunt = true
			if sfx != null: sfx.play_stunt()
			stunt_triggered.emit("SHED ROOF SKIM", "+150 STYLE", Color(1.0, 0.78, 0.28))
		if not _trick_low_razor and dp.z < -8.0 and dp.z > -35.0 and dp.y < 1.85 and spd > 8.0:
			_trick_low_razor = true
			_run_bonus_pts += 120
			score += 120
			landed_stunt = true
			if sfx != null: sfx.play_stunt()
			stunt_triggered.emit("LOW-ALTITUDE RAZOR", "+120 STYLE", Color(0.38, 1.0, 0.68))
		if not _trick_windmill and Vector2(dp.x - 9.5, dp.z + 26.5).length() < 4.4 and dp.y > 2.2 and dp.y < 7.8 and spd > 5.5:
			_trick_windmill = true
			_run_bonus_pts += 200
			score += 200
			landed_stunt = true
			if sfx != null: sfx.play_stunt()
			stunt_triggered.emit("WINDMILL SLALOM", "+200 STYLE", Color(1.0, 0.56, 0.92))
		var wb_h := get_node_or_null("../HomesteadWorldBuilder") as HomesteadWorldBuilder
		if not _trick_hawk and wb_h != null and dp.distance_to(wb_h.get_hawk_position()) < 4.8 and spd > 4.5:
			_trick_hawk = true
			_run_bonus_pts += 250
			score += 250
			landed_stunt = true
			if sfx != null: sfx.play_stunt()
			stunt_triggered.emit("HAWK ESCORT", "+250 STYLE", Color(1.0, 0.86, 0.34))
		if landed_stunt and haptics != null:
			haptics.pulse_stunt()
		if landed_stunt and _stunt_chatter_cd <= 0.0:
			current_quote = STUNT_REACT_QUOTES[randi() % STUNT_REACT_QUOTES.size()]
			_stunt_chatter_cd = 4.5

	# Check mud puddle hazard on any falling item
	for it in items:
		if not it.is_carried and not it.is_on_table and it.global_position.y < 0.25:
			var d_mud := Vector2(it.global_position.x - mud_puddle_pos.x, it.global_position.z - mud_puddle_pos.z).length()
			if d_mud < mud_puddle_radius:
				it.ruin_in_mud()

	# 90-Second Outhouse Rush countdown clock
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
				"score": score,
				"deliveries": rush_deliveries,
				"bullseyes": rush_bullseyes,
				"is_new_best": is_best,
				"best_score": upgrades.best_rush_score if upgrades != null else score
			})
			return

	# Occupant panic climb & live mid-run intercom escalations
	var panic_rate: float = minf(2.0, 0.85 + float(round_num - 1) * 0.14)
	panic_pct = minf(100.0, panic_pct + panic_rate * delta)
	outhouse.panic_level = panic_pct
	if _panic_stage == 0 and panic_pct >= 45.0:
		_panic_stage = 1
		_push_radio_chatter(PANIC_45_QUOTES)
	elif _panic_stage == 1 and panic_pct >= 75.0:
		_panic_stage = 2
		_push_radio_chatter(PANIC_75_QUOTES)
	elif _panic_stage == 2 and panic_pct >= 90.0:
		_panic_stage = 3
		_push_radio_chatter(PANIC_90_QUOTES)
	if panic_pct >= 100.0:
		toast_requested.emit("OCCUPANT PANICKED! Resetting request — hustle!", true)
		streak = 1
		panic_pct = 15.0
		_panic_stage = 0

	# Emit HUD snapshot
	var weather_names := ["GOLDEN HR", "RAINSTORM", "NIGHT RUN"]
	hud_updated.emit({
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

	# Update 3D glowing vertical objective beacon
	if _beacon != null and _beacon.is_inside_tree():
		var is_carrying: bool = (drone.carried_item != null)
		var tgt_xz: Vector3 = Vector3(0.0, 7.0, -38.4) if is_carrying else Vector3(current_req.global_position.x, 8.0, current_req.global_position.z)
		_beacon.global_position = tgt_xz
		var bcol: Color = Color(1.0, 0.88, 0.22, 0.34) if (is_carrying and drone.is_target_locked) else (Color(1.0, 0.68, 0.20, 0.22) if is_carrying else Color(0.28, 1.0, 0.66, 0.22))
		_beacon_mat.albedo_color = bcol
		_beacon_mat.emission = Color(bcol.r, bcol.g, bcol.b)

func _push_radio_chatter(pool: Array[String]) -> void:
	if pool.is_empty():
		return
	current_quote = pool[randi() % pool.size()]
	if sfx != null:
		sfx.play_radio_squelch()

func _pick_next_request() -> void:
	if items.is_empty():
		return
	if round_num == 1:
		current_req = items[0]
	else:
		current_req = items[randi() % items.size()]
	panic_pct = 8.0
	_panic_stage = 0
	var quotes: Array = REQUEST_QUOTES.get(current_req.item_id, ["\"Need supplies out here ASAP!\""])
	current_quote = quotes[randi() % quotes.size()]
	toast_requested.emit("OUTHOUSE ALERT #%d: %s needed!" % [round_num, current_req.display_name], false)

func _on_payload_delivered(item: PayloadItem, is_skill_shot: bool) -> void:
	if item != current_req:
		toast_requested.emit("Wrong item! They yelled for %s!" % current_req.display_name, true)
		item.respawn_to_table()
		return
	var express_bonus: int = 200 if (_run_timer > 0.5 and _run_timer < 9.0) else 0
	var base: int = 300 + int((100.0 - panic_pct) * 5.0) + int(item.integrity * 2.0) + express_bonus
	var pts: int = base * (2 if is_skill_shot else 1) * streak
	var grade: String = "S+" if (is_skill_shot or _run_bonus_pts >= 150) else ("A" if express_bonus > 0 else "B")
	score += pts
	deliveries += 1
	round_num += 1
	if is_rush_mode:
		rush_deliveries += 1
		if is_skill_shot:
			rush_bullseyes += 1
		var time_add: float = 14.0 if is_skill_shot else 8.0
		rush_time_left += time_add
		toast_requested.emit("+%ds RUSH TIME EXTENSION!" % int(time_add), false)
	streak = mini(5, streak + 1)
	drone.battery_pct = minf(100.0, drone.battery_pct + 20.0)
	item.respawn_to_table()
	var is_new_rec: bool = false
	if upgrades != null:
		is_new_rec = upgrades.record_delivery(score, streak, _run_timer)
		if hud != null and _upgrade_menu_open:
			hud.refresh_upgrade_panel(upgrades, score, true)
	if sfx != null:
		sfx.play_delivery(is_skill_shot)
	if haptics != null:
		haptics.pulse_delivery(is_skill_shot)
	if outhouse != null:
		outhouse.flash_delivery_lantern(is_skill_shot)
	var wb := get_node_or_null("../HomesteadWorldBuilder") as HomesteadWorldBuilder
	if wb != null:
		wb.spawn_delivery_burst(is_skill_shot)

	var medal: String = "GOLD" if _run_timer < 7.5 else ("SILVER" if _run_timer < 11.0 else "BRONZE")
	var rec_tag: String = " · NEW RECORD!" if is_new_rec else ""
	if is_skill_shot:
		stunt_triggered.emit("RANK %s [%s] · CRESCENT BULLSEYE 2x" % [grade, medal], "%.1fs%s  +%d PTS" % [_run_timer, rec_tag, pts], Color(1.0, 0.84, 0.22))
		toast_requested.emit(BULLSEYE_PRAISE[randi() % BULLSEYE_PRAISE.size()], false)
	else:
		stunt_triggered.emit("RANK %s [%s] · %s DELIVERED" % [grade, medal, item.display_name.to_upper()], "%.1fs%s  +%d PTS" % [_run_timer, rec_tag, pts], Color(0.35, 1.0, 0.68))

	if deliveries == 3 and weather_idx == 0:
		_apply_weather(1)
	elif deliveries == 5 and weather_idx == 1:
		_apply_weather(2)
	_pick_next_request()

func _on_item_ruined(_item: PayloadItem, reason: String) -> void:
	streak = 1
	current_quote = MUD_RUIN_QUOTES[randi() % MUD_RUIN_QUOTES.size()]
	if sfx != null: sfx.play_alert()
	if haptics != null: haptics.pulse_alert()
	toast_requested.emit(reason, true)

func _on_battery_depleted() -> void:
	toast_requested.emit("BATTERY DEPLETED! Returning drone to porch charging pad.", true)
	drone.battery_pct = 100.0
	drone.reset_to_pad()

func _apply_weather(idx: int) -> void:
	weather_idx = idx
	if drone != null:
		drone.is_raining = (idx == 1)
	if world_env == null or world_env.environment == null or sun == null:
		return
	var env := world_env.environment
	var lookdev := get_node_or_null("../PBRLookdevLoader") as PBRLookdevLoader
	if lookdev != null:
		lookdev.load_hdri("res://assets/textures/sky_storm.hdr" if idx == 1 else "res://assets/textures/sky_golden_hour.hdr")
	if idx == 0: # Golden Hour (crisp filmic contrast, rich shadows)
		sun.light_color = Color(1.0, 0.78, 0.52)
		sun.light_energy = 1.85
		env.volumetric_fog_density = 0.0042
		env.volumetric_fog_albedo = Color(0.96, 0.80, 0.60)
		env.tonemap_exposure = 0.84
	elif idx == 1: # Rainstorm
		sun.light_color = Color(0.68, 0.78, 0.88)
		sun.light_energy = 0.75
		env.volumetric_fog_density = 0.014
		env.volumetric_fog_albedo = Color(0.45, 0.52, 0.58)
		env.tonemap_exposure = 0.82
	else: # Night Run
		sun.light_color = Color(0.42, 0.56, 0.78)
		sun.light_energy = 0.24
		env.volumetric_fog_density = 0.012
		env.volumetric_fog_albedo = Color(0.08, 0.12, 0.18)
		env.tonemap_exposure = 0.86
