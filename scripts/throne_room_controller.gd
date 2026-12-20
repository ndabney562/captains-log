extends Node3D
class_name ThroneRoomController

## Captain's Log v0.9.0 — "In-Law Backyard BBQ: The Throne Room"
## Inside-the-outhouse physical comedy & social-stealth multitasking:
## - Food = Real Physics (Brisket = steady, Gas Sushi = Gurgle Surges, 5-Alarm Chili = Seismic Tremors)
## - Dad-in-Law ("Big Dave") periodically bangs on the door -> Kick it shut before Cover blows!
## - Mom-in-Law / Brother-in-Law text your phone -> Fire off a 1-tap excuse!
## - Relief milestones trigger urgent Outhouse Crises -> Seamless Drone Rescue across the BBQ!

signal crisis_triggered(milestone_idx: int)
signal session_completed(log_entry: Dictionary)
signal strain_redlined()
signal door_kicked(bonus_pts: int)
signal excuse_sent(bonus_pts: int, excuse_text: String)
signal inlaw_alert(message: String)
signal text_received()

enum MealPreset { BRISKET, GAS_SUSHI, FIVE_ALARM_CHILI }

const MEAL_DATA: Array[Dictionary] = [
	{
		"name": "Dad's Double Brisket",
		"tag": "CHILL · 1.0x",
		"mult": 1.0,
		"strain_rate": 27.0,
		"relief_rate": 16.5,
		"surge_interval": 99.0,
		"tremor_amp": 0.0,
		"milestones": [35.0, 72.0],
		"flavor": "Smoked 14 hours by Big Dave. Heavy, steady, honorable."
	},
	{
		"name": "Uncle Rick's Gas Sushi",
		"tag": "RISKY · 1.5x",
		"mult": 1.5,
		"strain_rate": 33.0,
		"relief_rate": 14.8,
		"surge_interval": 6.5,
		"tremor_amp": 0.012,
		"milestones": [28.0, 58.0, 84.0],
		"flavor": "Lukewarm spicy tuna from the cooler. Random Gurgle Surges!"
	},
	{
		"name": "Big Dave's 5-Alarm Chili",
		"tag": "CHAOS · 2.2x",
		"mult": 2.2,
		"strain_rate": 40.0,
		"relief_rate": 13.5,
		"surge_interval": 4.2,
		"tremor_amp": 0.028,
		"milestones": [22.0, 48.0, 74.0, 90.0],
		"flavor": "Ghost peppers + pride. Seismic stall tremors & rapid surges!"
	}
]

const DOOR_KNOCK_QUOTES: Array[String] = [
	"BIG DAVE: \"You alright in there, sport?!\"",
	"BIG DAVE: \"Brisket's coming off the smoker! Move it!\"",
	"BIG DAVE: \"Wait... is that a DRONE I hear?!\"",
	"BROTHER-IN-LAW: \"Bro you've been in there 20 minutes!\""
]

const INLAW_TEXTS: Array[Dictionary] = [
	{
		"sender": "Mom-in-Law",
		"body": "Family photo in 60 seconds! Where are you??",
		"excuse": "Grabbing extra ice!"
	},
	{
		"sender": "Mom-in-Law",
		"body": "Did you take the last roll from the guest bath?",
		"excuse": "Must've been Barnaby!"
	},
	{
		"sender": "Brother-in-Law",
		"body": "Dude why is your drone hovering over Dad's grill lol",
		"excuse": "Getting B-roll for Dad!"
	},
	{
		"sender": "Dad-in-Law",
		"body": "Don't tell me my chili got to you, city boy.",
		"excuse": "Best chili ever, Dave!"
	}
]

var is_active: bool = false
var meal_idx: int = 1
var relief_pct: float = 0.0
var strain_pct: float = 0.0
var composure_pct: float = 100.0
var inlaw_suspicion_pct: float = 0.0
var is_pushing: bool = false
var waiting_for_supply: bool = false
var crises_cleared: int = 0
var session_number: int = 1

# Active In-Law Stall Hazards
var door_knock_active: bool = false
var door_knock_timer: float = 0.0
var door_knock_quote: String = ""
var text_alert_active: bool = false
var text_alert_timer: float = 0.0
var text_sender: String = ""
var text_body: String = ""
var text_excuse: String = ""

var _next_milestone_i: int = 0
var _redline_cd: float = 0.0
var _surge_timer: float = 5.0
var _knock_cd: float = 8.5
var _text_cd: float = 13.0
var _time: float = 0.0
var _kick_shake: float = 0.0
var _base_cam_pos: Vector3 = Vector3(0.0, 1.52, -0.32)

var throne_cam: Camera3D
var _tp_tube: MeshInstance3D
var _door_bot: MeshInstance3D
var _door_latch: MeshInstance3D
var _interior_light: OmniLight3D

func _ready() -> void:
	position = Vector3(0.0, 0.0, -40.0)
	_build_interior_set()

func _build_interior_set() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.36, 0.24, 0.15)
	wood.roughness = 0.90

	var dark_wood := StandardMaterial3D.new()
	dark_wood.albedo_color = Color(0.22, 0.14, 0.09)
	dark_wood.roughness = 0.92

	var tube_mat := StandardMaterial3D.new()
	tube_mat.albedo_color = Color(0.68, 0.56, 0.42)
	tube_mat.roughness = 0.88

	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.55, 0.58, 0.62)
	metal.metallic = 0.82
	metal.roughness = 0.35

	for sx: float in [-0.88, 0.88]:
		var wall := MeshInstance3D.new()
		var wm := BoxMesh.new(); wm.size = Vector3(0.08, 2.6, 1.9)
		wall.mesh = wm; wall.material_override = wood
		wall.position = Vector3(sx, 1.35, 0.0)
		add_child(wall)

	_door_bot = MeshInstance3D.new()
	var dbm := BoxMesh.new(); dbm.size = Vector3(1.8, 1.28, 0.06)
	_door_bot.mesh = dbm; _door_bot.material_override = dark_wood
	_door_bot.position = Vector3(0.0, 0.64, 0.92)
	add_child(_door_bot)

	var door_top := MeshInstance3D.new()
	var dtm := BoxMesh.new(); dtm.size = Vector3(1.8, 0.62, 0.06)
	door_top.mesh = dtm; door_top.material_override = dark_wood
	door_top.position = Vector3(0.0, 2.38, 0.92)
	add_child(door_top)

	_door_latch = MeshInstance3D.new()
	var lm := BoxMesh.new(); lm.size = Vector3(0.24, 0.06, 0.08)
	_door_latch.mesh = lm; _door_latch.material_override = metal
	_door_latch.position = Vector3(0.62, 1.24, 0.86)
	add_child(_door_latch)

	var holder := MeshInstance3D.new()
	var hm := CylinderMesh.new(); hm.top_radius = 0.015; hm.bottom_radius = 0.015; hm.height = 0.22
	holder.mesh = hm; holder.material_override = metal
	holder.position = Vector3(0.76, 1.18, 0.42)
	holder.rotation.z = PI * 0.5
	add_child(holder)

	_tp_tube = MeshInstance3D.new()
	var tm := CylinderMesh.new(); tm.top_radius = 0.048; tm.bottom_radius = 0.048; tm.height = 0.14
	_tp_tube.mesh = tm; _tp_tube.material_override = tube_mat
	_tp_tube.position = Vector3(0.74, 1.18, 0.42)
	_tp_tube.rotation.z = PI * 0.5
	add_child(_tp_tube)

	_interior_light = OmniLight3D.new()
	_interior_light.light_color = Color(1.0, 0.74, 0.40)
	_interior_light.light_energy = 1.9
	_interior_light.omni_range = 4.5
	_interior_light.position = Vector3(0.0, 2.15, 0.25)
	add_child(_interior_light)

	throne_cam = Camera3D.new()
	throne_cam.name = "ThroneCamera"
	throne_cam.fov = 72.0
	throne_cam.position = _base_cam_pos
	throne_cam.rotation = Vector3(-0.04, PI, 0.0)
	add_child(throne_cam)

func start_session(preset_idx: int) -> void:
	meal_idx = clampi(preset_idx, 0, MEAL_DATA.size() - 1)
	relief_pct = 0.0
	strain_pct = 0.0
	composure_pct = 100.0
	inlaw_suspicion_pct = 0.0
	is_pushing = false
	waiting_for_supply = false
	crises_cleared = 0
	_next_milestone_i = 0
	_redline_cd = 0.0
	door_knock_active = false
	text_alert_active = false
	_knock_cd = 9.0
	_text_cd = 14.0
	_surge_timer = float(MEAL_DATA[meal_idx]["surge_interval"])
	enter_throne_view()

func enter_throne_view() -> void:
	is_active = true
	is_pushing = false
	if throne_cam != null:
		throne_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func exit_to_drone_view() -> void:
	is_active = false
	is_pushing = false
	door_knock_active = false
	text_alert_active = false
	if throne_cam != null:
		throne_cam.current = false

func on_supply_delivered(was_bullseye: bool) -> void:
	waiting_for_supply = false
	crises_cleared += 1
	composure_pct = minf(100.0, composure_pct + (28.0 if was_bullseye else 18.0))
	inlaw_suspicion_pct = maxf(0.0, inlaw_suspicion_pct - (14.0 if was_bullseye else 8.0))
	strain_pct = maxf(0.0, strain_pct - 35.0)
	_knock_cd = 6.0
	enter_throne_view()

func add_inlaw_suspicion(amount: float) -> void:
	inlaw_suspicion_pct = clampf(inlaw_suspicion_pct + amount, 0.0, 100.0)
	if inlaw_suspicion_pct >= 100.0:
		composure_pct = maxf(0.0, composure_pct - 15.0)
		inlaw_suspicion_pct = 65.0
		inlaw_alert.emit("COVER BLOWN! Big Dave knows you're hiding in the outhouse!")

func kick_door_shut() -> void:
	if not door_knock_active:
		return
	door_knock_active = false
	_knock_cd = randf_range(11.0, 16.0)
	_text_cd = maxf(_text_cd, 3.0)
	_kick_shake = 0.075
	inlaw_suspicion_pct = maxf(0.0, inlaw_suspicion_pct - 6.0)
	door_kicked.emit(120)

func send_excuse_reply() -> void:
	if not text_alert_active:
		return
	var exc: String = text_excuse
	text_alert_active = false
	_text_cd = randf_range(13.0, 19.0)
	_knock_cd = maxf(_knock_cd, 3.0)
	inlaw_suspicion_pct = maxf(0.0, inlaw_suspicion_pct - 10.0)
	excuse_sent.emit(100, exc)

func set_pushing(active: bool) -> void:
	is_pushing = active and is_active and not waiting_for_supply

func get_current_meal() -> Dictionary:
	return MEAL_DATA[meal_idx]

func get_next_milestone_pct() -> float:
	var ms: Array = MEAL_DATA[meal_idx]["milestones"]
	if _next_milestone_i < ms.size():
		return float(ms[_next_milestone_i])
	return 100.0

func _process(delta: float) -> void:
	_time += delta
	if _tp_tube != null:
		_tp_tube.rotation.x += delta * (3.8 if waiting_for_supply else 0.4)

	if not is_active or get_tree().paused:
		return

	if _redline_cd > 0.0:
		_redline_cd -= delta

	var meal: Dictionary = MEAL_DATA[meal_idx]
	var key_push: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E)
	var pushing_now: bool = (is_pushing or key_push) and not waiting_for_supply

	# Food-driven physical surges (Gas Sushi & 5-Alarm Chili)
	if not waiting_for_supply and float(meal["surge_interval"]) < 50.0:
		_surge_timer -= delta
		if _surge_timer <= 0.0:
			_surge_timer = float(meal["surge_interval"]) * randf_range(0.75, 1.25)
			strain_pct = minf(94.0, strain_pct + (14.0 if meal_idx == 2 else 10.0))
			inlaw_alert.emit("GURGLE SURGE! Release to breathe!" if meal_idx == 1 else "5-ALARM TREMOR! Hold on!")

	# In-Law Door Knock Hazard (Big Dave banging on the door)
	if not waiting_for_supply:
		if not door_knock_active:
			_knock_cd -= delta
			if _knock_cd <= 0.0 and not text_alert_active:
				door_knock_active = true
				door_knock_timer = 3.6
				door_knock_quote = DOOR_KNOCK_QUOTES[randi() % DOOR_KNOCK_QUOTES.size()]
				inlaw_alert.emit(door_knock_quote)
		else:
			door_knock_timer -= delta
			if _door_bot != null:
				_door_bot.position.z = 0.92 + sin(_time * 48.0) * 0.025
			if _door_latch != null:
				_door_latch.rotation.z = sin(_time * 55.0) * 0.25
			if door_knock_timer <= 0.0:
				door_knock_active = false
				_knock_cd = randf_range(10.0, 14.0)
				composure_pct = maxf(0.0, composure_pct - 12.0)
				add_inlaw_suspicion(20.0)
				inlaw_alert.emit("BIG DAVE JIGGLED THE LATCH! In-Law Suspicion +20%!")

		# In-Law Incoming Text Hazard
		if not text_alert_active:
			_text_cd -= delta
			if _text_cd <= 0.0 and not door_knock_active:
				var pick: Dictionary = INLAW_TEXTS[randi() % INLAW_TEXTS.size()]
				text_alert_active = true
				text_alert_timer = 5.0
				text_sender = str(pick["sender"])
				text_body = str(pick["body"])
				text_excuse = str(pick["excuse"])
				text_received.emit()
		else:
			text_alert_timer -= delta
			if text_alert_timer <= 0.0:
				text_alert_active = false
				_text_cd = randf_range(12.0, 17.0)
				add_inlaw_suspicion(18.0)
				inlaw_alert.emit("IGNORED %s's TEXT! Suspicion +18%%!" % text_sender.to_upper())

	if not door_knock_active:
		if _door_bot != null: _door_bot.position.z = 0.92
		if _door_latch != null: _door_latch.rotation.z = 0.0

	if pushing_now:
		var in_sweet_spot: bool = (strain_pct >= 35.0 and strain_pct <= 78.0)
		var speed_mult: float = 1.48 if in_sweet_spot else 0.95
		relief_pct = minf(100.0, relief_pct + float(meal["relief_rate"]) * speed_mult * delta)
		strain_pct = minf(100.0, strain_pct + float(meal["strain_rate"]) * delta)

		if strain_pct >= 96.0 and _redline_cd <= 0.0:
			_redline_cd = 1.15
			composure_pct = maxf(0.0, composure_pct - 12.0)
			add_inlaw_suspicion(8.0)
			strain_pct = 60.0
			strain_redlined.emit()
	else:
		strain_pct = maxf(0.0, strain_pct - 50.0 * delta)

	# Camera shake from strain + chili tremors + door knocking
	if throne_cam != null:
		var strain_sh: float = clampf((strain_pct - 50.0) / 50.0, 0.0, 1.0) * 0.026
		var tremor_sh: float = float(meal["tremor_amp"]) if pushing_now else 0.0
		var knock_sh: float = 0.020 if door_knock_active else 0.0
		_kick_shake = maxf(0.0, _kick_shake - delta * 0.30)
		var shake: float = strain_sh + tremor_sh + knock_sh + _kick_shake
		throne_cam.position = _base_cam_pos + Vector3(sin(_time * 44.0) * shake, cos(_time * 51.0) * shake, 0.0)
		throne_cam.fov = lerpf(throne_cam.fov, 72.0 - clampf(strain_pct / 100.0, 0.0, 1.0) * 5.0, delta * 8.0)

	# Check crisis milestones
	var milestones: Array = meal["milestones"]
	if not waiting_for_supply and _next_milestone_i < milestones.size():
		if relief_pct >= float(milestones[_next_milestone_i]):
			relief_pct = float(milestones[_next_milestone_i])
			waiting_for_supply = true
			is_pushing = false
			door_knock_active = false
			text_alert_active = false
			var idx: int = _next_milestone_i
			_next_milestone_i += 1
			crisis_triggered.emit(idx)
			return

	# Session victory at 100% Relief
	if relief_pct >= 100.0 and not waiting_for_supply:
		is_active = false
		door_knock_active = false
		text_alert_active = false
		var grade: String = "S+" if (composure_pct >= 88.0 and inlaw_suspicion_pct < 35.0) else ("A" if composure_pct >= 72.0 else ("B" if composure_pct >= 50.0 else "C"))
		var entry := {
			"log_num": session_number,
			"meal_name": str(meal["name"]),
			"mult": float(meal["mult"]),
			"composure": int(round(composure_pct)),
			"suspicion": int(round(inlaw_suspicion_pct)),
			"crises": crises_cleared,
			"grade": grade,
			"summary": "Log #%d — Survived %s at Big Dave's BBQ! %d crises cleared · %d%% Dignity · %d%% In-Law Suspicion." % [session_number, str(meal["name"]), crises_cleared, int(round(composure_pct)), int(round(inlaw_suspicion_pct))]
		}
		session_number += 1
		session_completed.emit(entry)
