extends RigidBody3D
class_name DroneController

## Studio 6-DOF Quadcopter Flight Controller (Godot 4 Forward+)
## Jitter-free physics: locks angular axes in Stabilized mode and drives smooth banking on AttitudeRig;
## unlocks full angular rate torque in Acro FPV mode. Supports WASD/Arrows + Mouse + Gamepad Mode 2.

signal cargo_changed(item: PayloadItem)
signal flight_mode_changed(is_acro: bool)
signal camera_mode_changed(mode_name: String)
signal battery_depleted()

enum CameraMode { FPV, DROP_CAM, CHASE }

@export_group("Airframe & Propulsion")
@export var dry_mass_kg: float = 1.15
@export var max_tilt_deg: float = 22.0
@export var boost_tilt_deg: float = 32.0
@export var max_horiz_speed: float = 13.5
@export var boost_multiplier: float = 1.55
@export var climb_speed: float = 6.8
@export var yaw_rate_rad: float = 2.4
@export var mouse_sensitivity: float = 0.0026

@export_group("Acro FPV Rates")
@export var acro_pitch_rate: float = 3.2
@export var acro_roll_rate: float = 3.6
@export var acro_thrust_ratio: float = 2.35

@export_group("Winch & Battery")
@export var winch_length: float = 0.65
@export var auto_hook_radius: float = 1.55
@export var battery_drain_base: float = 0.25

var is_acro: bool = false
var cam_mode: CameraMode = CameraMode.FPV
var battery_pct: float = 100.0
var rssi_dbm: float = -38.0
var throttle_norm: float = 0.45
var wind_vector: Vector3 = Vector3(1.1, 0.0, 0.3)
var spotlight_on: bool = false
var nvg_on: bool = false
var is_raining: bool = false

# Phase 4A Upgrade Flags
var upgrade_lipo_6s: bool = false
var upgrade_waterproof: bool = false
var upgrade_gyro_winch: bool = false
var upgrade_crossfire: bool = false

var yaw_rad: float = 0.0
var pitch_rad: float = 0.0
var roll_rad: float = 0.0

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
@onready var chase_pivot: Node3D = $ChasePivot
@onready var spotlight: SpotLight3D = $GimbalPivot/NoseSpotlight
@onready var optics_rect: ColorRect = $OpticsLayer/FPVOpticsRect
@onready var visual_rig: Node3D = $VisualRig
@onready var props: Array[Node3D] = [
	$VisualRig/PropFL,
	$VisualRig/PropFR,
	$VisualRig/PropRL,
	$VisualRig/PropRR
]

var _fpv_frame: Node3D

func _ready() -> void:
	mass = dry_mass_kg
	linear_damp = 0.75
	angular_damp = 6.0
	gravity_scale = 1.0
	spawn_transform = global_transform
	_apply_angular_locks()
	_build_fpv_prop_guards()
	_apply_camera_mode()
	_set_mouse_capture(true)

func _build_fpv_prop_guards() -> void:
	# Subtle carbon-fiber front prop guard tips in lower corners of FPV lens
	_fpv_frame = Node3D.new()
	_fpv_frame.name = "FPVPropGuards"
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.08, 0.10, 0.12)
	cmat.metallic = 0.72
	cmat.roughness = 0.34
	for side in [-0.23, 0.23]:
		var g := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.082
		tm.outer_radius = 0.095
		g.mesh = tm
		g.material_override = cmat
		g.position = Vector3(side, -0.145, -0.25)
		_fpv_frame.add_child(g)
	fpv_cam.add_child(_fpv_frame)

func _apply_angular_locks() -> void:
	axis_lock_angular_x = not is_acro
	axis_lock_angular_y = not is_acro
	axis_lock_angular_z = not is_acro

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
		yaw_rad -= event.relative.x * mouse_sensitivity
		_gimbal_pitch = clampf(_gimbal_pitch - event.relative.y * mouse_sensitivity * 0.75, -1.25, 0.35)

	if event.is_action_pressed("toggle_flight_mode"):
		is_acro = not is_acro
		_apply_angular_locks()
		flight_mode_changed.emit(is_acro)
	elif event.is_action_pressed("cycle_camera"):
		cam_mode = ((int(cam_mode) + 1) % 3) as CameraMode
		_apply_camera_mode()
	elif event.is_action_pressed("toggle_spotlight"):
		spotlight_on = not spotlight_on
		spotlight.light_energy = 7.5 if spotlight_on else 0.0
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
	if _fpv_frame != null:
		_fpv_frame.visible = (cam_mode == CameraMode.FPV)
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

	# Ground effect cushion
	if global_position.y < 1.1:
		apply_central_force(Vector3.UP * ((1.1 - global_position.y) * 3.8 * mass))

	# Crosswind force
	var wind_drag := 0.48 if (carried_item != null and carried_item.item_id == "tp") else 0.24
	apply_central_force(wind_vector * wind_drag * mass)

	if carried_item != null:
		_step_carried_payload(delta)

	# Spin props visually
	var spin_speed := 38.0 + throttle_norm * 48.0 + (22.0 if boosting else 0.0)
	for i in props.size():
		props[i].rotate_y(spin_speed * (1.0 if i % 2 == 0 else -1.0) * delta)

	# Dynamic FPV FOV punch
	var target_fov := 86.0 + minf(14.0, linear_velocity.length() * 0.85) + (8.0 if boosting else 0.0)
	fpv_cam.fov = lerpf(fpv_cam.fov, target_fov, delta * 6.0)

	# Battery & pad recharge
	var on_pad := global_position.distance_to(spawn_transform.origin) < 1.8 and global_position.y < 1.6
	if on_pad:
		battery_pct = minf(100.0, battery_pct + delta * 25.0)
	else:
		var drain_mult := 0.65 if upgrade_lipo_6s else 1.0
		var drain := (battery_drain_base + throttle_norm * 0.32 + load_kg * 0.16 + (0.32 if boosting else 0.0)) * drain_mult * delta
		battery_pct = maxf(0.0, battery_pct - drain)
		if battery_pct <= 0.0:
			battery_depleted.emit()

	# RF RSSI & optical static shader
	var dist := global_position.distance_to(spawn_transform.origin)
	var shed_penalty := 0.0 if upgrade_crossfire else (24.0 if global_position.distance_to(Vector3(-10.0, 1.5, -22.0)) < 7.2 else 0.0)
	var dist_factor := 0.38 if upgrade_crossfire else 0.78
	rssi_dbm = -36.0 - dist * dist_factor - shed_penalty
	var static_amt := clampf((-rssi_dbm - 62.0) / 42.0, 0.0, 0.85)
	_update_optics_shader(static_amt)

func _step_stabilized(delta: float, fwd_in: float, str_in: float, yaw_in: float, thr_in: float, boosting: bool, load_kg: float) -> void:
	yaw_rad += yaw_in * yaw_rate_rad * delta

	var fwd_dir := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
	var right_dir := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	var lipo_spd := 1.15 if upgrade_lipo_6s else 1.0
	var speed_cap := (max_horiz_speed * lipo_spd * (boost_multiplier if boosting else 1.0)) / sqrt(mass / dry_mass_kg)
	var desired_vel := fwd_dir * (fwd_in * speed_cap) + right_dir * (str_in * speed_cap * 0.88)
	desired_vel.y = thr_in * climb_speed * lipo_spd

	var vel_err := desired_vel - linear_velocity
	var force := Vector3(vel_err.x * 5.6, vel_err.y * 6.8 + 9.81, vel_err.z * 5.6) * mass
	apply_central_force(force)

	var tilt_rad := deg_to_rad(boost_tilt_deg if boosting else max_tilt_deg)
	pitch_rad = lerpf(pitch_rad, -fwd_in * tilt_rad, clampf(delta * 9.0, 0.0, 1.0))
	roll_rad = lerpf(roll_rad, -str_in * tilt_rad, clampf(delta * 9.0, 0.0, 1.0))

	# Smooth visual & camera attitude (zero physics fighting!)
	gimbal_pivot.rotation = Vector3(pitch_rad + _gimbal_pitch, yaw_rad, roll_rad)
	visual_rig.rotation = Vector3(pitch_rad, yaw_rad, roll_rad)
	chase_pivot.rotation = Vector3(0.0, yaw_rad, 0.0)
	drop_cam.rotation = Vector3(-PI * 0.5, yaw_rad, 0.0)

	throttle_norm = clampf(0.42 + thr_in * 0.3 + Vector2(fwd_in, str_in).length() * 0.22 + load_kg * 0.1 + (0.22 if boosting else 0.0), 0.1, 1.0)

func _step_acro(delta: float, fwd_in: float, str_in: float, yaw_in: float, thr_in: float, boosting: bool) -> void:
	var local_torque := Vector3(-fwd_in * acro_pitch_rate, yaw_in * yaw_rate_rad, -str_in * acro_roll_rate)
	apply_torque(global_transform.basis * local_torque * mass * 2.2)

	var thr := clampf(0.48 + thr_in * 0.45 + (0.2 if boosting else 0.0), 0.05, 1.0)
	throttle_norm = thr
	apply_central_force(global_transform.basis.y * (mass * 9.81 * acro_thrust_ratio * thr))

	pitch_rad = rotation.x
	yaw_rad = rotation.y
	roll_rad = rotation.z
	gimbal_pivot.rotation = Vector3(_gimbal_pitch, 0.0, 0.0)
	visual_rig.rotation = Vector3.ZERO

func _step_carried_payload(delta: float) -> void:
	var rest := Vector3(0.0, -winch_length, 0.0)
	var sway_scale := 0.45 if upgrade_gyro_winch else 1.0
	var spring := (rest - _pendulum_offset) * 24.0
	var inertia_pull := -linear_velocity * 0.075 * sway_scale
	var wind_pull := wind_vector * 0.06 * sway_scale
	_pendulum_vel += (spring + inertia_pull + wind_pull) * delta
	_pendulum_vel *= maxf(0.0, 1.0 - delta * 4.2)
	_pendulum_offset = (_pendulum_offset + _pendulum_vel * delta).normalized() * winch_length

	carried_item.global_position = global_position + _pendulum_offset
	carried_item.global_rotation = Vector3(pitch_rad * 0.6 * sway_scale, yaw_rad, roll_rad * 0.6 * sway_scale)

	var bank_deg := 0.0 if upgrade_gyro_winch else rad_to_deg(maxf(absf(pitch_rad), absf(roll_rad)))
	carried_item.tick_carried(delta, bank_deg, is_raining and not upgrade_waterproof)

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
	yaw_rad = 0.0
	pitch_rad = 0.0
	roll_rad = 0.0
	_gimbal_pitch = -0.14

func _update_optics_shader(static_amt: float) -> void:
	var mat := optics_rect.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("static_intensity", static_amt)
	mat.set_shader_parameter("nvg_amount", 1.0 if nvg_on else 0.0)
