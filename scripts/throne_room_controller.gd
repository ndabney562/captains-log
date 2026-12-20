extends Node3D
class_name ThroneRoomController

## Captain's Log — Phase 1: Inside the Outhouse ("The Throne Room")
## First-person seated interior with wooden plank walls, spinning empty TP tube,
## crescent-moon door cutout overlooking the yard, and the Push-vs-Breathe rhythm mini-game!
## Hitting relief milestones triggers live Outhouse Crises that seamlessly launch Drone Rescue.

signal crisis_triggered(milestone_idx: int)
signal session_completed(log_entry: Dictionary)
signal strain_redlined()

enum MealPreset { TRAIL_MIX, GAS_SUSHI, THREE_ALARM_CHILI }

const MEAL_DATA: Array[Dictionary] = [
	{
		"name": "Trail Mix & Coffee",
		"tag": "CHILL · 1.0x",
		"mult": 1.0,
		"strain_rate": 28.0,
		"relief_rate": 16.5,
		"milestones": [35.0, 72.0],
		"flavor": "A civilized morning constitutional with mild turbulence."
	},
	{
		"name": "Gas Station Sushi",
		"tag": "RISKY · 1.5x",
		"mult": 1.5,
		"strain_rate": 38.0,
		"relief_rate": 14.5,
		"milestones": [28.0, 58.0, 84.0],
		"flavor": "Questionable spicy tuna at mile marker 42. All hands on deck."
	},
	{
		"name": "Three-Alarm Chili",
		"tag": "CHAOS · 2.2x",
		"mult": 2.2,
		"strain_rate": 48.0,
		"relief_rate": 13.0,
		"milestones": [22.0, 48.0, 74.0, 90.0],
		"flavor": "Category-5 gastrointestinal squall. Brace the timber walls."
	}
]

var is_active: bool = false
var meal_idx: int = 1
var relief_pct: float = 0.0
var strain_pct: float = 0.0
var composure_pct: float = 100.0
var is_pushing: bool = false
var waiting_for_supply: bool = false
var crises_cleared: int = 0
var session_number: int = 1

var _next_milestone_i: int = 0
var _redline_cd: float = 0.0
var _time: float = 0.0
var _base_cam_pos: Vector3 = Vector3(0.0, 1.52, -0.32)

var throne_cam: Camera3D
var _tp_tube: MeshInstance3D
var _interior_light: OmniLight3D

func _ready() -> void:
	# Position inside the outhouse at (0, 0, -40) facing +Z toward the sunlit yard & cabin porch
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

	# Left & Right rustic interior plank trim strips (frame the seated POV)
	for sx: float in [-0.88, 0.88]:
		var wall := MeshInstance3D.new()
		var wm := BoxMesh.new(); wm.size = Vector3(0.08, 2.6, 1.9)
		wall.mesh = wm; wall.material_override = wood
		wall.position = Vector3(sx, 1.35, 0.0)
		add_child(wall)

	# Front door upper & lower planks framing a bright viewport slit to the yard
	var door_bot := MeshInstance3D.new()
	var dbm := BoxMesh.new(); dbm.size = Vector3(1.8, 1.28, 0.06)
	door_bot.mesh = dbm; door_bot.material_override = dark_wood
	door_bot.position = Vector3(0.0, 0.64, 0.92)
	add_child(door_bot)

	var door_top := MeshInstance3D.new()
	var dtm := BoxMesh.new(); dtm.size = Vector3(1.8, 0.62, 0.06)
	door_top.mesh = dtm; door_top.material_override = dark_wood
	door_top.position = Vector3(0.0, 2.38, 0.92)
	add_child(door_top)

	# Door latch handle on the right side
	var latch := MeshInstance3D.new()
	var lm := BoxMesh.new(); lm.size = Vector3(0.24, 0.06, 0.08)
	latch.mesh = lm; latch.material_override = metal
	latch.position = Vector3(0.62, 1.24, 0.86)
	add_child(latch)

	# Wall-mounted empty cardboard TP roll dispenser on the right wall!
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

	# Warm interior lantern bulb
	_interior_light = OmniLight3D.new()
	_interior_light.light_color = Color(1.0, 0.74, 0.40)
	_interior_light.light_energy = 1.8
	_interior_light.omni_range = 4.5
	_interior_light.position = Vector3(0.0, 2.15, 0.25)
	add_child(_interior_light)

	# Seated First-Person Camera looking out (+Z) across the sunlit yard to the cabin!
	throne_cam = Camera3D.new()
	throne_cam.name = "ThroneCamera"
	throne_cam.fov = 72.0
	throne_cam.position = _base_cam_pos
	throne_cam.rotation = Vector3(-0.04, PI, 0.0) # Face +Z (toward cabin porch)
	add_child(throne_cam)

func start_session(preset_idx: int) -> void:
	meal_idx = clampi(preset_idx, 0, MEAL_DATA.size() - 1)
	relief_pct = 0.0
	strain_pct = 0.0
	composure_pct = 100.0
	is_pushing = false
	waiting_for_supply = false
	crises_cleared = 0
	_next_milestone_i = 0
	_redline_cd = 0.0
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
	if throne_cam != null:
		throne_cam.current = false

func on_supply_delivered(was_bullseye: bool) -> void:
	waiting_for_supply = false
	crises_cleared += 1
	composure_pct = minf(100.0, composure_pct + (28.0 if was_bullseye else 18.0))
	strain_pct = maxf(0.0, strain_pct - 35.0)
	enter_throne_view()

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
		# Empty cardboard tube mocks you by slowly spinning when waiting for TP
		_tp_tube.rotation.x += delta * (3.5 if waiting_for_supply else 0.4)

	if not is_active or get_tree().paused:
		return

	if _redline_cd > 0.0:
		_redline_cd -= delta

	var key_push: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E)
	var pushing_now: bool = (is_pushing or key_push) and not waiting_for_supply
	var meal: Dictionary = MEAL_DATA[meal_idx]

	if pushing_now:
		# Sweet spot is 35%..78% strain: 1.45x relief speed!
		var in_sweet_spot: bool = (strain_pct >= 35.0 and strain_pct <= 78.0)
		var speed_mult: float = 1.45 if in_sweet_spot else 0.95
		relief_pct = minf(100.0, relief_pct + float(meal["relief_rate"]) * speed_mult * delta)
		strain_pct = minf(100.0, strain_pct + float(meal["strain_rate"]) * delta)

		if strain_pct >= 96.0 and _redline_cd <= 0.0:
			_redline_cd = 1.15
			composure_pct = maxf(0.0, composure_pct - 16.0)
			strain_pct = 62.0
			strain_redlined.emit()
	else:
		# Breathing vents strain smoothly
		strain_pct = maxf(0.0, strain_pct - 44.0 * delta)

	# Camera tremble scaled by strain
	if throne_cam != null:
		var shake: float = clampf((strain_pct - 55.0) / 45.0, 0.0, 1.0) * 0.028
		throne_cam.position = _base_cam_pos + Vector3(sin(_time * 42.0) * shake, cos(_time * 49.0) * shake, 0.0)
		throne_cam.fov = lerpf(throne_cam.fov, 72.0 - clampf(strain_pct / 100.0, 0.0, 1.0) * 5.0, delta * 8.0)

	# Check crisis milestones
	var milestones: Array = meal["milestones"]
	if not waiting_for_supply and _next_milestone_i < milestones.size():
		if relief_pct >= float(milestones[_next_milestone_i]):
			relief_pct = float(milestones[_next_milestone_i])
			waiting_for_supply = true
			is_pushing = false
			var idx: int = _next_milestone_i
			_next_milestone_i += 1
			crisis_triggered.emit(idx)
			return

	# Check session victory (100% Relief!)
	if relief_pct >= 100.0 and not waiting_for_supply:
		is_active = false
		var grade: String = "S+" if composure_pct >= 90.0 else ("A" if composure_pct >= 75.0 else ("B" if composure_pct >= 50.0 else "C"))
		var entry := {
			"log_num": session_number,
			"meal_name": str(meal["name"]),
			"mult": float(meal["mult"]),
			"composure": int(round(composure_pct)),
			"crises": crises_cleared,
			"grade": grade,
			"summary": "Log #%d — Survived %s. Cleared %d outhouse crises with %d%% dignity intact." % [session_number, str(meal["name"]), crises_cleared, int(round(composure_pct))]
		}
		session_number += 1
		session_completed.emit(entry)
