class_name BigDave
extends Node3D
## Big Dave walks a loop around the barbecue and stops to look after the grill.
## The recorded walk is driven by the ground he covers, so his planted foot stays planted.

const MODEL := "res://assets/models/bbq_big_dave.glb"
## Ground covered by one loop of the "walk" clip. tools/build_big_dave_walker.py prints it.
const STRIDE_M := 1.214
const SPEED := 1.0
## Seconds to start, stop, and turn towards the grill.
const EASE := 0.6
const GRILL_PAUSE := 6.0
const GRILL := Vector2(5.4, -14.2)
## The loop as x, z. It starts beside the grill and keeps clear of the table, light post and laundry line.
const LOOP: Array[Vector2] = [Vector2(4.35, -14.2), Vector2(3.7, -16.2), Vector2(2.1, -17.2), Vector2(0.4, -16.5),
	Vector2(-0.4, -14.6), Vector2(0.1, -12.6), Vector2(1.7, -12.0), Vector2(3.4, -12.5)]

var _path := Curve2D.new()  # baked every 5 cm in setup(): the default of 5 is meant for pixels
var _length := 0.0
var _along := 0.0
var _pause := 0.0
var _speed := 0.0
var _anim: AnimationPlayer
var _walk_len := 1.0
var _ground: Callable

## False when the model is missing, so the yard can fall back to simple shapes.
func setup(ground: Callable) -> bool:
	_ground = ground
	_path.bake_interval = 0.05
	for i in LOOP.size() + 1:
		var n := LOOP.size()
		var handle := (LOOP[(i + 1) % n] - LOOP[(i - 1 + n) % n]) / 6.0
		_path.add_point(LOOP[i % n], -handle, handle)
	_length = _path.get_baked_length()
	_place(0.0)
	var packed: PackedScene = load(MODEL) if ResourceLoader.exists(MODEL) else null
	if packed == null:
		return false
	var model := packed.instantiate()
	add_child(model)
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim == null or not _anim.has_animation("walk") or not _anim.has_animation("idle"):
		push_warning("Big Dave's model has no walk and idle clips")
		_anim = null
		return true
	for clip in ["walk", "idle"]:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_walk_len = _anim.get_animation("walk").length
	_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_anim.play("walk")
	return true

## True for a spot on his way, so the yard can keep big plants off it.
static func on_the_way(x: float, z: float, margin: float) -> bool:
	for i in LOOP.size():
		var spot := Vector2(x, z)
		if spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, LOOP[i], LOOP[(i + 1) % LOOP.size()])) < margin:
			return true
	return false

## What he can spot: near enough, roughly in front of him, and above the chairs and tables.
const SIGHT_M := 16.0
const SIGHT_HALF_DEG := 55.0
const HIDDEN_BELOW_M := 2.2

var speed_mult: float = 1.0
var sight_range_mult: float = 1.0
var sight_angle_mult: float = 1.0
var grill_pause_override: float = -1.0

func apply_challenge_params(params: Dictionary) -> void:
	speed_mult = float(params.get("dave_speed", SPEED)) / SPEED
	sight_range_mult = float(params.get("dave_sight_m", SIGHT_M)) / SIGHT_M
	sight_angle_mult = float(params.get("dave_sight_half_deg", SIGHT_HALF_DEG)) / SIGHT_HALF_DEG
	grill_pause_override = float(params.get("dave_grill_pause", GRILL_PAUSE))

func reset_challenge_params() -> void:
	speed_mult = 1.0
	sight_range_mult = 1.0
	sight_angle_mult = 1.0
	grill_pause_override = -1.0

func _effective_speed() -> float:
	return SPEED * maxf(0.1, speed_mult)

func _effective_grill_pause() -> float:
	return grill_pause_override if grill_pause_override >= 0.0 else GRILL_PAUSE

func can_see(point: Vector3) -> bool:
	var to := Vector2(point.x - position.x, point.z - position.z)
	if to.length() > SIGHT_M * sight_range_mult or point.y - position.y < HIDDEN_BELOW_M:
		return false
	return absf(rad_to_deg(to.angle_to(Vector2(sin(rotation.y), cos(rotation.y))))) <= SIGHT_HALF_DEG * sight_angle_mult

func at_grill() -> bool:
	return _pause > 0.0

func loop_seconds() -> float:
	return _length / _effective_speed() + _effective_grill_pause() + EASE * 2.0

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	var spd := _effective_speed()
	if _pause > 0.0:
		_pause -= delta
		_speed = 0.0
		if _pause <= 0.0:
			_play("walk")
	else:
		var left := _length - _along
		# Slow down so that he arrives at the grill standing still.
		var target := minf(spd, sqrt(2.0 * left * spd / EASE) + 0.02)
		_speed = minf(move_toward(_speed, spd, delta * spd / EASE), target)
		_along += minf(_speed * delta, left)
		if _along >= _length - 0.0001:
			_along = 0.0
			_pause = _effective_grill_pause()
			_play("idle")
	_place(delta)
	if _anim != null:
		var walking := _anim.current_animation == "walk"
		_anim.speed_scale = maxf(_speed, 0.15) * _walk_len / STRIDE_M if walking else 1.0
		_anim.advance(delta)

func _play(clip: String) -> void:
	if _anim != null:
		_anim.play(clip, EASE)

func _place(delta: float) -> void:
	var here := _path.sample_baked(_along, true)
	position = Vector3(here.x, _ground.call(here.x, here.y), here.y)
	var ahead := _path.sample_baked(minf(_along + 0.05, _length), true) - _path.sample_baked(maxf(_along - 0.05, 0.0), true)
	if _pause > EASE:
		ahead = GRILL - here
	var yaw := atan2(ahead.x, ahead.y)
	if delta <= 0.0:
		rotation.y = yaw
	else:
		rotation.y = rotate_toward(rotation.y, yaw, delta * 2.6)
