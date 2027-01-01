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
signal braced()

const KNOCK_SECONDS := 4.0
const TEXT_SECONDS := 7.0
const BRACE_COOLDOWN := 2.2

var is_active: bool = false
var chapter: Dictionary = StoryChapters.at(0)
var _chapter_idx: int = 0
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
var _brace_cd: float = 0.0
var _preflight_beat_done: bool = false
var _surge_timer: float = 5.0
var _knock_cd: float = 8.5
var _text_cd: float = 13.0
var _text_order: Array = []
var _time: float = 0.0
var _kick_shake: float = 0.0
var _base_cam_pos: Vector3 = Vector3(0.0, 1.52, -0.32)

var throne_cam: Camera3D
var room: OuthouseInterior

func _ready() -> void:
	position = Vector3(0.0, 0.0, -40.0)
	_build_interior_set()

func _build_interior_set() -> void:
	room = OuthouseInterior.new()
	room.build(
		HomesteadWorldBuilder.pbr_mat("res://assets/textures/wood_planks", Vector3.ONE, 0.86, 0.0),
		HomesteadWorldBuilder.pbr_mat("res://assets/textures/corrugated_metal", Vector3(2.0, 2.0, 1.0), 0.42, 0.72))
	add_child(room)

	throne_cam = Camera3D.new()
	throne_cam.name = "ThroneCamera"
	throne_cam.fov = 72.0
	throne_cam.position = _base_cam_pos
	throne_cam.rotation = Vector3(-0.04, PI, 0.0)
	add_child(throne_cam)

func start_chapter(ch_idx: int) -> void:
	chapter = StoryChapters.at(ch_idx)
	_chapter_idx = clampi(ch_idx, 0, StoryChapters.count() - 1)
	_text_order.clear()
	relief_pct = 0.0
	strain_pct = 0.0
	composure_pct = 100.0
	inlaw_suspicion_pct = 0.0
	waiting_for_supply = false
	is_caught = false
	times_seen = 0
	_errand_i = 0
	_redline_cd = 0.0
	_brace_cd = 0.0
	_preflight_beat_done = false
	_kick_shake = 0.0
	_knock_cd = _between(chapter["knock"])
	_text_cd = minf(_between(chapter["text"]), 2.2)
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
	_show_outside(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func exit_to_drone_view() -> void:
	is_active = false
	clear_hazards()
	if throne_cam != null:
		throne_cam.current = false
	_show_outside(true)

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

func brace() -> bool:
	if not is_active or is_caught or waiting_for_supply or door_knock_active or _brace_cd > 0.0:
		return false
	_brace_cd = BRACE_COOLDOWN
	strain_pct = maxf(0.0, strain_pct - 26.0)
	composure_pct = minf(100.0, composure_pct + 4.0)
	braced.emit()
	return true

func brace_ready() -> bool:
	return _brace_cd <= 0.0 and is_active and not waiting_for_supply and not door_knock_active

func _between(span: Vector2) -> float:
	return randf_range(span.x, span.y)

func _process(delta: float) -> void:
	_time += delta
	if not is_active or is_caught or get_tree().paused:
		return
	_redline_cd = maxf(0.0, _redline_cd - delta)
	_brace_cd = maxf(0.0, _brace_cd - delta)
	var key_push: bool = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E)
	var pushing_now: bool = (is_pushing or key_push) and not waiting_for_supply and not door_knock_active
	is_straining = pushing_now
	var next := errand()
	if not waiting_for_supply:
		_step_surge(delta)
		_step_knock(delta)
		var before_errand := next.is_empty() or relief_pct < float(next["at"])
		if not _preflight_beat_done and _errand_i == 0 and relief_pct >= 16.0 and before_errand and not door_knock_active and not text_alert_active:
			_preflight_beat_done = true
			_text_cd = 0.0
		_step_text(delta)
		if is_caught:
			return
	_rattle_door()

	if pushing_now:
		var steady: bool = strain_pct >= 35.0 and strain_pct <= 78.0
		var cap := float(next["at"]) if not next.is_empty() else 100.0
		relief_pct = minf(maxf(relief_pct, cap), relief_pct + float(chapter["relief_rate"]) * (1.48 if steady else 0.95) * delta)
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

	if not waiting_for_supply and not next.is_empty() and relief_pct >= float(next["at"]) and not text_alert_active:
		relief_pct = float(next["at"])
		waiting_for_supply = true
		clear_hazards()
		crisis_triggered.emit(_errand_i)
	elif relief_pct >= 100.0 and not waiting_for_supply and next.is_empty():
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
			is_pushing = false # the Push button hides, and a hidden button never says it was let go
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
				_text_order = StoryChapters.texts_for_chapter(_chapter_idx)
				_text_order.shuffle()
			if chapter["id"] == "brisket" and _errand_i == 0:
				for idx in range(_text_order.size() - 1, -1, -1):
					if str(_text_order[idx]["body"]).contains("drone"):
						_text_order.remove_at(idx)
				if _text_order.is_empty():
					_text_order = StoryChapters.texts_for_chapter(_chapter_idx)
					_text_order.shuffle()
			text = _text_order.pop_back()
			_preflight_beat_done = true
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
	room.door.position.z = OuthouseInterior.FRONT + sin(_time * 48.0) * 0.018 * on
	room.latch.rotation.z = sin(_time * 55.0) * 0.25 * on

## The outhouse seen from the yard stands around the room, so it steps aside while the camera is inside.
func _show_outside(on: bool) -> void:
	var outside := get_node_or_null("../../Outhouse") as Node3D
	if outside == null: outside = get_node_or_null("../Outhouse") as Node3D
	if outside != null: outside.visible = on

func _shake_camera(delta: float, pushing_now: bool) -> void:
	if throne_cam == null:
		return
	_kick_shake = maxf(0.0, _kick_shake - delta * 0.30)
	var shake: float = clampf((strain_pct - 50.0) / 50.0, 0.0, 1.0) * 0.026 + _kick_shake
	shake += float(chapter["tremor"]) if pushing_now else 0.0
	shake += 0.020 if door_knock_active else 0.0
	throne_cam.position = _base_cam_pos + Vector3(sin(_time * 44.0) * shake, cos(_time * 51.0) * shake, 0.0)
	throne_cam.fov = lerpf(throne_cam.fov, 72.0 - clampf(strain_pct / 100.0, 0.0, 1.0) * 5.0, delta * 8.0)
