extends RigidBody3D
class_name DroneController

## Studio 6-DOF PID Quadcopter Flight Controller (Godot 4 Forward+)
## Supports Stabilized (Cine/GPS) & Acro Rate FPV, Mouse + Keyboard + Gamepad Mode 2,
## ground effect, crosswind drift, 4S LiPo battery sag, and physical magnetic-winch cargo.

signal cargo_changed(item: PayloadItem)
signal flight_mode_changed(is_acro: bool)
signal camera_mode_changed(mode_name: String)
signal battery_depleted()

enum CameraMode { FPV, DROP_CAM, CHASE }

@export_group("Airframe & Propulsion")
@export var dry_mass_kg: float = 1.15
@export var max_tilt_deg: float = 24.0
@export var boost_tilt_deg: float = 34.0
@export var max_horiz_speed: float = 13.0
@export var boost_multiplier: float = 1.55
@export var climb_speed: float = 6.5
@export var yaw_rate_rad: float = 2.4
@export var mouse_sensitivity: float = 0.0028

@export_group("Acro FPV Rates")
@export var acro_pitch_rate: float = 3.2
@export var acro_roll_rate: float = 3.6
@export var acro_thrust_ratio: float = 2.35

@export_group("Winch & Battery")
@export var winch_length: float = 0.65
@export var auto_hook_radius: float = 1.45
@export var battery_drain_base: float = 0.28

var is_acro: bool = false
var cam_mode: CameraMode = CameraMode.FPV
var battery_pct: float = 100.0
var rssi_dbm: float = -38.0
var throttle_norm: float = 0.45
var wind_vector: Vector3 = Vector3(1.1, 0.0, 0.3)
var spotlight_on: bool = false
var nvg_on: bool = false

var carried_item: PayloadItem = null
var spawn_transform: Transform3D
var _gimbal_pitch: float = -0.14
var _mouse_captured: bool = false
var _pendulum_offset: Vector3 = Vector3(0.0, -0.65, 0.0)
var _pendulum_vel: Vector3 = Vector3.ZERO

@onready var fpv_cam: Camera3D = $GimbalPivot/FPVCamera
@onready var drop_cam: Camera3D = $DropCamera
@onready var chase_cam: Camera3D = $ChasePivot/ChaseCamera
@onready var gimbal_pivot: Node3D = $GimbalPivot
@onready var spotlight: SpotLight3D = $GimbalPivot/NoseSpotlight
@onready var optics_rect: ColorRect = $OpticsLayer/FPVOpticsRect
@onready var visual_rig: Node3D = $VisualRig
@onready var props: Array[Node3D] = [
	$VisualRig/PropFL,
	$VisualRig/PropFR,
	$VisualRig/PropRL,
	$VisualRig/PropRR
]

func _ready() -> void:
	mass = dry_mass_kg
	linear_damp = 0.65
	angular_damp = 5.5
	gravity_scale = 1.0
	spawn_transform = global_transform
	_apply_camera_mode()
	_set_mouse_capture(true)

func _set_mouse_capture(captured: bool) -> void:
	_mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_set_mouse_capture(not _mouse_captured)
		return

	if event is InputEventMouseButton and event.pressed and not _mouse_captured:
		_set_mouse_capture(true)
		return

	if event is InputEventMouseMotion and _mouse_captured:
		# Smooth yaw + camera gimbal pitch look
		rotate_y(-event.relative.x * mouse_sensitivity)
		_gimbal_pitch = clamp(_gimbal_pitch - event.relative.y * mouse_sensitivity * 0.75, -1.25, 0.35)
		gimbal_pivot.rotation.x = _gimbal_pitch

	if event.is_action_pressed("toggle_flight_mode"):
		is_acro = not is_acro
		flight_mode_changed.emit(is_acro)
	elif event.is_action_pressed("cycle_camera"):
		cam_mode = ((int(cam_mode) + 1) % 3) as CameraMode
		_apply_camera_mode()
	elif event.is_action_pressed("toggle_spotlight"):
		spotlight_on = not spotlight_on
		spotlight.light_energy = 6.5 if spotlight_on else 0.0
	elif event.is_action_pressed("toggle_nvg"):
		nvg_on = not nvg_on
		_update_optics_shader(0.0)
	elif event.is_action_pressed("winch_action"):
		if carried_item != null:
			release_cargo()
	elif event.is_action_pressed("reset_drone"):
		reset_to_pad()

func _apply_camera_mode() -> void:
	fpv_cam.current = (cam_mode == CameraMode.FPV)
	drop_cam.current = (cam_mode == CameraMode.DROP_CAM)
	chase_cam.current = (cam_mode == CameraMode.CHASE)
	visual_rig.visible = (cam_mode == CameraMode.CHASE)
	var names := ["FPV", "DROP", "CHASE"]
	camera_mode_changed.emit(names[int(cam_mode)])

func _physics_process(delta: float) -> void:
	if battery_pct <= 0.0:
		return

	var fwd_in := Input.get_axis("move_backward", "move_forward")
	var str_in := Input.get_axis("move_left", "move_right")
	var yaw_in := Input.get_axis("yaw_right", "yaw_left")
	var thr_in := Input.get_axis("throttle_down", "throttle_up")
	var boosting := Input.is_action_pressed("turbo_boost") and (absf(fwd_in) > 0.1 or absf(str_in) > 0.1)

	var load_kg := carried_item.item_mass_kg if carried_item != null else 0.0
	mass = dry_mass_kg + load_kg

	if not is_acro:
		_step_stabilized(delta, fwd_in, str_in, yaw_in, thr_in, boosting, load_kg)
	else:
		_step_acro(delta, fwd_in, str_in, yaw_in, thr_in, boosting)

	# Ground effect lift cushion near terrain
	if global_position.y < 1.1:
		var cushion := (1.1 - global_position.y) * 3.8 * mass
		apply_central_force(Vector3.UP * cushion)

	# Wind force (toilet paper catches extra crosswind)
	var wind_drag := 0.28
	if carried_item != null and carried_item.item_id == "tp":
		wind_drag = 0.52
	apply_central_force(wind_vector * wind_drag * mass)

	# Update carried cargo pendulum & damage rules
	if carried_item != null:
		_step_carried_payload(delta)

	# Spin rotors visually
	var spin_speed := 38.0 + throttle_norm * 48.0 + (22.0 if boosting else 0.0)
	for i in props.size():
		var dir := 1.0 if (i % 2 == 0) else -1.0
		props[i].rotate_y(spin_speed * dir * delta)

	# Dynamic FPV FOV kick under speed / turbo boost
	var target_fov := 86.0 + minf(14.0, linear_velocity.length() * 0.9) + (8.0 if boosting else 0.0)
	fpv_cam.fov = lerpf(fpv_cam.fov, target_fov, delta * 6.0)

	# Battery drain (recharges when hovering/landed on porch charging pad)
	var on_pad := global_position.distance_to(spawn_transform.origin) < 1.8 and global_position.y < 1.6
	if on_pad:
		battery_pct = minf(100.0, battery_pct + delta * 24.0)
	else:
		var drain := (battery_drain_base + throttle_norm * 0.34 + load_kg * 0.18 + (0.35 if boosting else 0.0)) * delta
		battery_pct = maxf(0.0, battery_pct - drain)
		if battery_pct <= 0.0:
			battery_depleted.emit()

	# RF RSSI & optical static shader update
	var dist := global_position.distance_to(spawn_transform.origin)
	var shed_pos := Vector3(-10.0, 1.5, -22.0)
	var shed_penalty := 24.0 if global_position.distance_to(shed_pos) < 7.2 else 0.0
	rssi_dbm = -36.0 - dist * 0.8 - shed_penalty
	var static_amt := clampf((-rssi_dbm - 60.0) / 42.0, 0.0, 0.85)
	_update_optics_shader(static_amt)

func _step_stabilized(delta: float, fwd_in: float, str_in: float, yaw_in: float, thr_in: float, boosting: bool, load_kg: float) -> void:
	# Yaw rotation
	if absf(yaw_in) > 0.01:
		rotate_y(yaw_in * yaw_rate_rad * delta)

	# Compute horizontal world basis aligned to current yaw
	var yaw_angle := rotation.y
	var fwd_dir := Vector3(-sin(yaw_angle), 0.0, -cos(yaw_angle))
	var right_dir := Vector3(cos(yaw_angle), 0.0, -sin(yaw_angle))

	var speed_cap := (max_horiz_speed * (boost_multiplier if boosting else 1.0)) / sqrt(mass / dry_mass_kg)
	var desired_vel := fwd_dir * (fwd_in * speed_cap) + right_dir * (str_in * speed_cap * 0.88)
	desired_vel.y = thr_in * climb_speed

	# PID velocity-tracking thrust force (gravity compensation + snappy response)
	var vel_err := desired_vel - linear_velocity
	var force := Vector3(vel_err.x * 5.2, vel_err.y * 6.4 + 9.81, vel_err.z * 5.2) * mass
	apply_central_force(force)

	# Visual/physical attitude banking PID
	var tilt_rad := deg_to_rad(boost_tilt_deg if boosting else max_tilt_deg)
	var target_pitch := -fwd_in * tilt_rad
	var target_roll := -str_in * tilt_rad
	var eul := rotation
	eul.x = lerpf(eul.x, target_pitch, clampf(delta * 8.5, 0.0, 1.0))
	eul.z = lerpf(eul.z, target_roll, clampf(delta * 8.5, 0.0, 1.0))
	rotation = eul

	throttle_norm = clampf(0.42 + thr_in * 0.3 + Vector2(fwd_in, str_in).length() * 0.22 + load_kg * 0.1 + (0.22 if boosting else 0.0), 0.1, 1.0)

func _step_acro(delta: float, fwd_in: float, str_in: float, yaw_in: float, thr_in: float, boosting: bool) -> void:
	# Manual FPV rate torques
	var local_torque := Vector3(-fwd_in * acro_pitch_rate, yaw_in * yaw_rate_rad, -str_in * acro_roll_rate)
	apply_torque(global_transform.basis * local_torque * mass * 2.2)

	# Thrust along drone's local +Y up vector
	var thr := clampf(0.48 + thr_in * 0.45 + (0.2 if boosting else 0.0), 0.05, 1.0)
	throttle_norm = thr
	var thrust_force := global_transform.basis.y * (mass * 9.81 * acro_thrust_ratio * thr)
	apply_central_force(thrust_force)

func _step_carried_payload(delta: float) -> void:
	# Spring-damped pendulum physics for swinging winch payload
	var rest := Vector3(0.0, -winch_length, 0.0)
	var spring := (rest - _pendulum_offset) * 24.0
	var inertia_pull := -linear_velocity * 0.075
	var wind_pull := wind_vector * 0.06
	_pendulum_vel += (spring + inertia_pull + wind_pull) * delta
	_pendulum_vel *= maxf(0.0, 1.0 - delta * 4.2)
	_pendulum_offset = (_pendulum_offset + _pendulum_vel * delta).normalized() * winch_length

	carried_item.global_position = global_position + _pendulum_offset
	carried_item.global_rotation = Vector3(rotation.x * 0.6, rotation.y, rotation.z * 0.6)

	# Coffee mug spill check on steep banking
	var bank_deg := rad_to_deg(maxf(absf(rotation.x), absf(rotation.z)))
	carried_item.tick_carried(delta, bank_deg, false)

func hook_item(item: PayloadItem) -> void:
	if carried_item != null:
		return
	carried_item = item
	carried_item.attach_to_drone()
	_pendulum_offset = Vector3(0.0, -winch_length, 0.0)
	_pendulum_vel = Vector3.ZERO
	cargo_changed.emit(carried_item)

func release_cargo() -> PayloadItem:
	if carried_item == null:
		return null
	var released := carried_item
	carried_item = null
	released.release_with_velocity(linear_velocity)
	cargo_changed.emit(null)
	return released

func reset_to_pad() -> void:
	if carried_item != null:
		carried_item.respawn_to_table()
		carried_item = null
		cargo_changed.emit(null)
	global_transform = spawn_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_gimbal_pitch = -0.14
	gimbal_pivot.rotation.x = _gimbal_pitch

func _update_optics_shader(static_amt: float) -> void:
	var mat := optics_rect.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("static_intensity", static_amt)
	mat.set_shader_parameter("nvg_amount", 1.0 if nvg_on else 0.0)
