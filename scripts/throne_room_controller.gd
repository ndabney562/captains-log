extends Node3D
class_name ThroneRoomController

## Inside the outhouse: push without over-straining, hold the door, answer the family's texts.
## The chapter (StoryChapters) says how the meal behaves and when an errand calls for the drone.

signal crisis_triggered(errand_idx: int)
signal session_completed()
signal strain_redlined()
signal door_kicked()
signal excuse_sent(reply: Dictionary)
signal inlaw_alert(message: String)
signal text_received()
signal caught(reason: String)

const KNOCK_SECONDS := 4.0
const TEXT_SECONDS := 7.0

var is_active: bool = false
var chapter: Dictionary = StoryChapters.at(0)
var relief_pct: float = 0.0
var strain_pct: float = 0.0
var composure_pct: float = 100.0
var inlaw_suspicion_pct: float = 0.0
var is_pushing: bool = false
var waiting_for_supply: bool = false
var is_caught: bool = false
## Pushing right now, by button or key.
var is_straining: bool = false
## Times an in-law saw the drone or the shoes under the door.
var times_seen: int = 0

var door_knock_active: bool = false
var door_knock_timer: float = 0.0
var door_knock_quote: String = ""
var text_alert_active: bool = false
var text_alert_timer: float = 0.0
var text: Dictionary = StoryChapters.TEXTS[0]

var _errand_i: int = 0
var _redline_cd: float = 0.0
var _surge_timer: float = 5.0
var _knock_cd: float = 8.5
var _text_cd: float = 13.0
var _text_order: Array = []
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

func start_chapter(ch_idx: int) -> void:
	chapter = StoryChapters.at(ch_idx)
	relief_pct = 0.0
	strain_pct = 0.0
	composure_pct = 100.0
	inlaw_suspicion_pct = 0.0
	waiting_for_supply = false
	is_caught = false
	times_seen = 0
	_errand_i = 0
	_redline_cd = 0.0
	_kick_shake = 0.0
	_knock_cd = _between(chapter["knock"])
	_text_cd = _between(chapter["text"])
	_surge_timer = float(chapter["surge"])
	clear_hazards()
	enter_throne_view()

## Ends a knock or a text without a penalty.
func clear_hazards() -> void:
	is_pushing = false
	door_knock_active = false
	text_alert_active = false

func enter_throne_view() -> void:
	is_active = true
	is_pushing = false
	if throne_cam != null:
		throne_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func exit_to_drone_view() -> void:
	is_active = false
	clear_hazards()
	if throne_cam != null:
		throne_cam.current = false

func on_supply_delivered(was_bullseye: bool) -> void:
	waiting_for_supply = false
	_errand_i += 1
	composure_pct = minf(100.0, composure_pct + (22.0 if was_bullseye else 14.0))
	inlaw_suspicion_pct = maxf(0.0, inlaw_suspicion_pct - (20.0 if was_bullseye else 12.0))
	strain_pct = maxf(0.0, strain_pct - 35.0)
	_knock_cd = maxf(_knock_cd, 3.0)
	enter_throne_view()

## The errand in progress, or the next one. Empty when the chapter has no more.
func errand() -> Dictionary:
	var all: Array = chapter["errands"]
	return all[_errand_i] if _errand_i < all.size() else {}

func add_inlaw_suspicion(amount: float) -> void:
	inlaw_suspicion_pct = clampf(inlaw_suspicion_pct + amount, 0.0, 100.0)
	if inlaw_suspicion_pct >= 100.0:
		get_caught("seen")

func lose_dignity(amount: float) -> void:
	composure_pct = maxf(0.0, composure_pct - amount)
	if composure_pct <= 0.0:
		get_caught("dignity")

func get_caught(reason: String) -> void:
	if is_caught:
		return
	is_caught = true
	clear_hazards()
	caught.emit(reason)

func kick_door_shut() -> void:
	if not door_knock_active:
		return
	door_knock_active = false
	_knock_cd = _between(chapter["knock"])
	_text_cd = maxf(_text_cd, 3.0)
	_kick_shake = 0.075
	door_kicked.emit()

func send_reply(i: int) -> void:
	if not text_alert_active:
		return
	text_alert_active = false
	_text_cd = _between(chapter["text"])
	_knock_cd = maxf(_knock_cd, 3.0)
	inlaw_suspicion_pct = maxf(0.0, inlaw_suspicion_pct - 8.0)
	excuse_sent.emit(text["replies"][i])

func set_pushing(active: bool) -> void:
	is_pushing = active and is_active and not waiting_for_supply

func _between(span: Vector2) -> float:
	return randf_range(span.x, span.y)

func _process(delta: float) -> void:
	_time += delta
	if not is_active or is_caught or get_tree().paused:
		return
	_redline_cd = maxf(0.0, _redline_cd - delta)
	var key_push: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E)
	var pushing_now: bool = (is_pushing or key_push) and not waiting_for_supply
	is_straining = pushing_now
	if not waiting_for_supply:
		_step_surge(delta)
		_step_knock(delta)
		_step_text(delta)
		if is_caught:
			return
	_rattle_door()

	if pushing_now:
		var steady: bool = strain_pct >= 35.0 and strain_pct <= 78.0
		relief_pct = minf(100.0, relief_pct + float(chapter["relief_rate"]) * (1.48 if steady else 0.95) * delta)
		strain_pct = minf(100.0, strain_pct + float(chapter["strain_rate"]) * delta)
		if strain_pct >= 96.0 and _redline_cd <= 0.0:
			_redline_cd = 1.15
			strain_pct = 60.0
			strain_redlined.emit()
			lose_dignity(12.0)
			add_inlaw_suspicion(8.0)
			if is_caught:
				return
	else:
		strain_pct = maxf(0.0, strain_pct - 50.0 * delta)
	_shake_camera(delta, pushing_now)

	var next := errand()
	if not waiting_for_supply and not next.is_empty() and relief_pct >= float(next["at"]):
		relief_pct = float(next["at"])
		waiting_for_supply = true
		clear_hazards()
		crisis_triggered.emit(_errand_i)
	elif relief_pct >= 100.0 and not waiting_for_supply:
		is_active = false
		clear_hazards()
		session_completed.emit()

## Some meals push back on their own.
func _step_surge(delta: float) -> void:
	if float(chapter["surge"]) <= 0.0:
		return
	_surge_timer -= delta
	if _surge_timer <= 0.0:
		_surge_timer = float(chapter["surge"]) * randf_range(0.75, 1.25)
		strain_pct = minf(94.0, strain_pct + 12.0)
		inlaw_alert.emit("My stomach has opinions. Let go and breathe.")

func _step_knock(delta: float) -> void:
	if not door_knock_active:
		_knock_cd -= delta
		if _knock_cd <= 0.0 and not text_alert_active:
			var lines: Array = StoryChapters.KNOCKS["mom" if chapter["id"] == "knocking" else "dave"]
			door_knock_active = true
			door_knock_timer = KNOCK_SECONDS
			door_knock_quote = lines[randi() % lines.size()]
			inlaw_alert.emit(door_knock_quote)
		return
	door_knock_timer -= delta
	if door_knock_timer <= 0.0:
		door_knock_active = false
		_knock_cd = _between(chapter["knock"])
		times_seen += 1
		inlaw_alert.emit("The latch moved. They saw a shoe.")
		lose_dignity(12.0)
		add_inlaw_suspicion(24.0)

func _step_text(delta: float) -> void:
	if not text_alert_active:
		_text_cd -= delta
		if _text_cd <= 0.0 and not door_knock_active:
			if _text_order.is_empty():
				_text_order = StoryChapters.TEXTS.duplicate()
				_text_order.shuffle()
			text = _text_order.pop_back()
			text_alert_active = true
			text_alert_timer = TEXT_SECONDS
			text_received.emit()
		return
	text_alert_timer -= delta
	if text_alert_timer <= 0.0:
		text_alert_active = false
		_text_cd = _between(chapter["text"])
		inlaw_alert.emit("You left %s on read." % text["from"])
		add_inlaw_suspicion(18.0)

func _rattle_door() -> void:
	var on := 1.0 if door_knock_active else 0.0
	if _door_bot != null:
		_door_bot.position.z = 0.92 + sin(_time * 48.0) * 0.025 * on
	if _door_latch != null:
		_door_latch.rotation.z = sin(_time * 55.0) * 0.25 * on

func _shake_camera(delta: float, pushing_now: bool) -> void:
	if throne_cam == null:
		return
	_kick_shake = maxf(0.0, _kick_shake - delta * 0.30)
	var shake: float = clampf((strain_pct - 50.0) / 50.0, 0.0, 1.0) * 0.026 + _kick_shake
	shake += float(chapter["tremor"]) if pushing_now else 0.0
	shake += 0.020 if door_knock_active else 0.0
	throne_cam.position = _base_cam_pos + Vector3(sin(_time * 44.0) * shake, cos(_time * 51.0) * shake, 0.0)
	throne_cam.fov = lerpf(throne_cam.fov, 72.0 - clampf(strain_pct / 100.0, 0.0, 1.0) * 5.0, delta * 8.0)
