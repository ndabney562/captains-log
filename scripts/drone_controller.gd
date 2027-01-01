extends RigidBody3D
class_name DroneController

## Studio 6-DOF Carbon FPV Quadcopter Controller (Godot 4.8)
## v0.6.0 Flight Overhaul:
## - Intuitive, controllable cruise speeds + exponential stick curves + crisp air-braking
## - Defaults to smooth 3rd-person Chase Cam (V / CAM cycles CHASE -> FPV -> DROP)
## - Stabilized FPV gimbal horizon (no nauseating 34-deg camera lurch)
## - Smart Target-Lock Drop Assist + generous magnetic auto-hook (2.35m)
## - Retina-normalized mobile touch-look & Bluetooth gamepad support

signal cargo_changed(item: PayloadItem)
signal flight_mode_changed(is_acro: bool)
signal camera_mode_changed(mode_name: String)
signal battery_depleted()
signal drop_target_locked()

enum CameraMode { CHASE, FPV, DROP_CAM }

@export_group("Airframe & Propulsion")
@export var dry_mass_kg: float = 1.15
@export var max_tilt_deg: float = 16.0
@export var boost_tilt_deg: float = 22.0
@export var max_horiz_speed: float = 8.4
@export var boost_multiplier: float = 1.60
@export var climb_speed: float = 4.5
@export var yaw_rate_rad: float = 1.95
@export var mouse_sensitivity: float = 0.0020
@export var base_fov: float = 82.0

@export_group("Acro FPV Rates")
@export var acro_pitch_rate: float = 2.4
@export var acro_roll_rate: float = 2.8
@export var acro_thrust_ratio: float = 2.15

@export_group("Winch & Battery")
@export var winch_length: float = 0.65
@export var auto_hook_radius: float = 3.0
@export var battery_drain_base: float = 0.18

var is_acro: bool = false
var cam_mode: CameraMode = CameraMode.CHASE
var battery_pct: float = 100.0
var rssi_dbm: float = -38.0
var throttle_norm: float = 0.45
var wind_vector: Vector3 = Vector3(0.7, 0.0, 0.2)
var spotlight_on: bool = false
var nvg_on: bool = false
var is_raining: bool = false
var is_target_locked: bool = false

# Upgrade Flags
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
var _chase_yaw: float = 0.0
const CHASE_OFFSET := Vector3(0.0, 0.95, 2.55)
var _chase_offset := CHASE_OFFSET
var _shake_amp: float = 0.0
var _time: float = 0.0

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

var _rear_leds: Array[StandardMaterial3D] = []
var _prop_wash: GPUParticles3D
var _drop_ring: MeshInstance3D
var _drop_ring_mat: StandardMaterial3D
const TP_JOINTS := 12
const TP_STEP := 0.11
var _tp_ribbon: MeshInstance3D
var _tp_pts: Array[Vector3] = []
var _was_on_target: bool = false
var _lock_ping_cd: float = 0.0

var _mouse_grace: float = 0.35
var _scroll_alt_impulse: float = 0.0
var agl_height: float = 2.0
var is_perched: bool = false
var is_mobile_device: bool = false
var parked: bool = false
## The climb key was already down at launch (it also pushes, indoors): it counts again once let go.
var _climb_held := false
## Where the current errand goes, and how close to it counts as over it.
var drop_target: Vector3 = Vector3(0.0, 1.8, -38.4)
var drop_radius: float = 2.65
var drain_scale: float = 1.0
var touch_move: Vector2 = Vector2.ZERO
var touch_throttle: float = 0.0
var touch_boost: bool = false
var _touch_hud: MobileTouchHud

func _ready() -> void:
	mass = dry_mass_kg
	linear_damp = 1.45
	angular_damp = 8.0
	gravity_scale = 1.0
	spawn_transform = global_transform
	_apply_angular_locks()
	_build_studio_drone_rig()
	_build_prop_wash_particles()
	_build_ballistic_drop_ring()
	_build_tp_ribbon()
	is_mobile_device = UiLook.by_touch()
	_apply_camera_mode()
	# Browsers reject pointer lock without a click; the first click in _unhandled_input or the menu takes it.
	if not is_mobile_device and not OS.has_feature("web"):
		_set_mouse_capture(true)
	_touch_hud = MobileTouchHud.new()
	_touch_hud.name = "MobileTouchHud"
	add_child(_touch_hud)
	_touch_hud.bind_drone(self)

func _curve_input(v: float) -> float:
	if absf(v) < 0.04:
		return 0.0
	return signf(v) * pow(clampf(absf(v), 0.0, 1.0), 1.45)

## A light left visible at zero energy still renders its shadow map, so hide it when it is off.
func _apply_spotlight() -> void:
	spotlight.visible = spotlight_on
	spotlight.light_energy = 8.5 if spotlight_on else 0.0
	spotlight.shadow_enabled = not HomesteadWorldBuilder.is_light_renderer()

func _build_studio_drone_rig() -> void:
	var old_body := visual_rig.get_node_or_null("BodyMesh") as Node3D
	if old_body != null:
		old_body.visible = false
	for p in props:
		p.visible = false

	var rig := Node3D.new()
	rig.name = "CarbonFPVRig"
	visual_rig.add_child(rig)

	var carbon := StandardMaterial3D.new()
	carbon.albedo_color = Color(0.09, 0.10, 0.12)
	carbon.metallic = 0.55
	carbon.roughness = 0.36

	var titanium := StandardMaterial3D.new()
	titanium.albedo_color = Color(0.62, 0.65, 0.68)
	titanium.metallic = 0.92
	titanium.roughness = 0.24

	var copper := StandardMaterial3D.new()
	copper.albedo_color = Color(0.82, 0.42, 0.18)
	copper.metallic = 0.88
	copper.roughness = 0.30

	var lipo_mat := StandardMaterial3D.new()
	lipo_mat.albedo_color = Color(0.14, 0.15, 0.18)
	lipo_mat.roughness = 0.55

	var strap_mat := StandardMaterial3D.new()
	strap_mat.albedo_color = Color(0.92, 0.56, 0.12)
	strap_mat.roughness = 0.65

	for py: float in [-0.015, 0.032]:
		var plate := MeshInstance3D.new()
		var pm := BoxMesh.new(); pm.size = Vector3(0.11, 0.012, 0.24)
		plate.mesh = pm; plate.material_override = carbon
		plate.position = Vector3(0.0, py, 0.0)
		rig.add_child(plate)

	for sx: float in [-0.042, 0.042]:
		for sz: float in [-0.085, 0.085]:
			var st := MeshInstance3D.new()
			var sm := CylinderMesh.new(); sm.top_radius = 0.006; sm.bottom_radius = 0.006; sm.height = 0.048
			st.mesh = sm; st.material_override = titanium
			st.position = Vector3(sx, 0.008, sz)
			rig.add_child(st)

	var batt := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(0.075, 0.052, 0.145)
	batt.mesh = bm; batt.material_override = lipo_mat
	batt.position = Vector3(0.0, 0.064, 0.015)
	rig.add_child(batt)

	var strap := MeshInstance3D.new()
	var stm := BoxMesh.new(); stm.size = Vector3(0.082, 0.058, 0.028)
	strap.mesh = stm; strap.material_override = strap_mat
	strap.position = Vector3(0.0, 0.064, 0.015)
	rig.add_child(strap)

	var cam_box := MeshInstance3D.new()
	var cbm := BoxMesh.new(); cbm.size = Vector3(0.052, 0.042, 0.046)
	cam_box.mesh = cbm; cam_box.material_override = carbon
	cam_box.position = Vector3(0.0, 0.018, -0.125)
	rig.add_child(cam_box)

	var lens := MeshInstance3D.new()
	var lm := CylinderMesh.new(); lm.top_radius = 0.016; lm.bottom_radius = 0.018; lm.height = 0.018
	lens.mesh = lm
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.05, 0.08, 0.14); lmat.metallic = 0.95; lmat.roughness = 0.06
	lens.material_override = lmat
	lens.position = Vector3(0.0, 0.018, -0.152)
	lens.rotation.x = PI * 0.5
	rig.add_child(lens)

	var ant_stem := MeshInstance3D.new()
	var asm := CylinderMesh.new(); asm.top_radius = 0.004; asm.bottom_radius = 0.005; asm.height = 0.11
	ant_stem.mesh = asm; ant_stem.material_override = carbon
	ant_stem.position = Vector3(0.0, 0.072, 0.13)
	ant_stem.rotation.x = 0.42
	rig.add_child(ant_stem)

	var ant_cap := MeshInstance3D.new()
	var acm := SphereMesh.new(); acm.radius = 0.018; acm.height = 0.036
	ant_cap.mesh = acm; ant_cap.material_override = strap_mat
	ant_cap.position = Vector3(0.0, 0.12, 0.152)
	rig.add_child(ant_cap)

	var arm_dirs: Array[Vector2] = [
		Vector2(-1.0, -1.0), Vector2(1.0, -1.0),
		Vector2(-1.0, 1.0),  Vector2(1.0, 1.0)
	]
	var prop_mat := StandardMaterial3D.new()
	prop_mat.albedo_color = Color(0.75, 0.80, 0.86, 0.22)
	prop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	prop_mat.roughness = 0.2
	prop_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var front_led_mat := StandardMaterial3D.new()
	front_led_mat.albedo_color = Color(1.0, 0.96, 0.86)
	front_led_mat.emission_enabled = true
	front_led_mat.emission = Color(1.0, 0.95, 0.82)
	front_led_mat.emission_energy_multiplier = 3.2

	for i: int in 4:
		var d: Vector2 = arm_dirs[i]
		var tip := Vector3(d.x * 0.21, -0.005, d.y * 0.21)

		var arm := MeshInstance3D.new()
		var am := BoxMesh.new(); am.size = Vector3(0.024, 0.012, 0.29)
		arm.mesh = am; arm.material_override = carbon
		arm.position = tip * 0.5
		arm.rotation.y = atan2(d.x, d.y)
		rig.add_child(arm)

		var stator := MeshInstance3D.new()
		var sm := CylinderMesh.new(); sm.top_radius = 0.022; sm.bottom_radius = 0.022; sm.height = 0.016
		stator.mesh = sm; stator.material_override = copper
		stator.position = tip + Vector3(0.0, 0.012, 0.0)
		rig.add_child(stator)

		var bell := MeshInstance3D.new()
		var bmesh := CylinderMesh.new(); bmesh.top_radius = 0.024; bmesh.bottom_radius = 0.024; bmesh.height = 0.016
		bell.mesh = bmesh; bell.material_override = titanium
		bell.position = tip + Vector3(0.0, 0.026, 0.0)
		rig.add_child(bell)

		var disc := MeshInstance3D.new()
		var dm := CylinderMesh.new(); dm.top_radius = 0.145; dm.bottom_radius = 0.145; dm.height = 0.004
		disc.mesh = dm; disc.material_override = prop_mat
		disc.position = tip + Vector3(0.0, 0.036, 0.0)
		rig.add_child(disc)

		var led := MeshInstance3D.new()
		var ledm := SphereMesh.new(); ledm.radius = 0.011; ledm.height = 0.022
		led.mesh = ledm
		if d.y < 0.0:
			led.material_override = front_led_mat
		else:
			var rled := StandardMaterial3D.new()
			rled.albedo_color = Color(1.0, 0.22, 0.18)
			rled.emission_enabled = true
			rled.emission = Color(1.0, 0.22, 0.18)
			rled.emission_energy_multiplier = 3.5
			led.material_override = rled
			_rear_leds.append(rled)
		led.position = tip + Vector3(0.0, -0.008, 0.0)
		rig.add_child(led)

func _build_prop_wash_particles() -> void:
	_prop_wash = GPUParticles3D.new()
	_prop_wash.name = "PropWashDust"
	_prop_wash.amount = 36
	_prop_wash.lifetime = 0.55
	_prop_wash.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_radius = 0.45
	pm.emission_ring_inner_radius = 0.15
	pm.emission_ring_height = 0.08
	pm.direction = Vector3(0.0, 0.25, 0.0)
	pm.spread = 85.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 3.2
	pm.gravity = Vector3(0.0, -1.8, 0.0)
	_prop_wash.process_material = pm

	SoftPuff.apply(_prop_wash, 0.3, Color(0.56, 0.47, 0.36, 0.40))
	_prop_wash.add_to_group(ShaderWarmup.GROUP)
	add_child(_prop_wash)

func _build_ballistic_drop_ring() -> void:
	_drop_ring = MeshInstance3D.new()
	_drop_ring.name = "BallisticDropPredictor"
	_drop_ring.top_level = true
	_drop_ring.visible = false
	var tm := TorusMesh.new()
	tm.inner_radius = 0.40
	tm.outer_radius = 0.43
	_drop_ring.mesh = tm
	_drop_ring_mat = StandardMaterial3D.new()
	_drop_ring_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.55)
	_drop_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_drop_ring.material_override = _drop_ring_mat
	_drop_ring.add_to_group(ShaderWarmup.GROUP)
	add_child(_drop_ring)

func _build_tp_ribbon() -> void:
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.86, 0.84, 0.80)
	paper.roughness = 0.95
	paper.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tp_ribbon = MeshInstance3D.new()
	_tp_ribbon.name = "PaperTrail"
	_tp_ribbon.top_level = true
	_tp_ribbon.visible = false
	_tp_ribbon.mesh = ImmediateMesh.new()
	_tp_ribbon.material_override = paper
	_tp_ribbon.custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
	add_child(_tp_ribbon)
	_tp_pts.resize(TP_JOINTS)
	_draw_tp_ribbon()  # so the warm-up has something to draw
	_tp_ribbon.add_to_group(ShaderWarmup.GROUP)

func _apply_angular_locks() -> void:
	axis_lock_angular_x = not is_acro
	axis_lock_angular_y = not is_acro
	axis_lock_angular_z = not is_acro

func _on_focus_out(is_web: bool = OS.has_feature("web")) -> void:
	if is_web:
		_mouse_captured = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_on_focus_out()

func _set_mouse_capture(captured: bool) -> void:
	if is_mobile_device:
		_mouse_captured = false
		return
	if captured and OS.has_feature("web") and not DisplayServer.window_is_focused():
		_mouse_captured = false
		return
	_mouse_captured = captured
	if captured: _mouse_grace = 0.35  # the first movement after a capture is a jump, not a turn
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE

func apply_touch_look(dx: float, dy: float) -> void:
	# Normalize by viewport width so iPhone Retina & desktop feel identically smooth
	var vp_w: float = maxf(640.0, get_viewport().get_visible_rect().size.x)
	var scale_f: float = 2.6 / vp_w
	yaw_rad -= dx * scale_f
	_gimbal_pitch = clampf(_gimbal_pitch - dy * scale_f * 0.65, -1.15, 0.25)

func get_camera_mode_name() -> String:
	var names: Array[String] = ["CHASE", "FPV", "DROP"]
	return names[int(cam_mode)]

func cycle_camera_mode() -> void:
	cam_mode = ((int(cam_mode) + 1) % 3) as CameraMode
	_apply_camera_mode()

func _unhandled_input(event: InputEvent) -> void:
	if parked:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_alt_impulse = clampf(_scroll_alt_impulse + 0.65, -1.0, 1.0)
			return
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_alt_impulse = clampf(_scroll_alt_impulse - 0.65, -1.0, 1.0)
			return
		if not _mouse_captured and not get_tree().paused:
			_set_mouse_capture(true)
			return

	if event is InputEventMouseMotion and _mouse_grace <= 0.0 and _mouse_captured:
		var moved: Vector2 = event.screen_relative * UiLook.look_scale(get_window())
		yaw_rad -= moved.x * mouse_sensitivity
		_gimbal_pitch = clampf(_gimbal_pitch - moved.y * mouse_sensitivity * 0.62, -1.15, 0.25)

	if event is InputEventJoypadButton and event.pressed:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.button_index == JOY_BUTTON_START:
			var esc_ev := InputEventKey.new()
			esc_ev.keycode = KEY_ESCAPE
			esc_ev.pressed = true
			Input.parse_input_event(esc_ev)
			return
		elif jb.button_index == JOY_BUTTON_B:
			reset_to_pad()
			return
		elif jb.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			spotlight_on = not spotlight_on
			_apply_spotlight()
			return

	if event.is_action_pressed("toggle_flight_mode"):
		is_acro = not is_acro
		_apply_angular_locks()
		flight_mode_changed.emit(is_acro)
	elif event.is_action_pressed("cycle_camera"):
		cycle_camera_mode()
	elif event.is_action_pressed("toggle_spotlight"):
		spotlight_on = not spotlight_on
		_apply_spotlight()
	elif event.is_action_pressed("toggle_nvg"):
		nvg_on = not nvg_on
		_update_optics_shader(0.0)
	elif event.is_action_pressed("winch_action"):
		if carried_item != null:
			release_cargo()
	elif event.is_action_pressed("reset_drone"):
		reset_to_pad()

func _apply_camera_mode() -> void:
	chase_cam.current = (cam_mode == CameraMode.CHASE)
	fpv_cam.current = (cam_mode == CameraMode.FPV)
	drop_cam.current = (cam_mode == CameraMode.DROP_CAM)
	visual_rig.visible = (cam_mode == CameraMode.CHASE)
	# Only show lens vignette/grain optics shader in FPV mode so Chase Cam is razor-sharp
	if optics_rect != null:
		optics_rect.visible = (cam_mode == CameraMode.FPV) or nvg_on
	camera_mode_changed.emit(get_camera_mode_name())

## A parked drone stands still and ignores every control, so nothing moves it while nobody is flying.
func set_parked(on: bool) -> void:
	parked = on
	_climb_held = not on and Input.is_action_pressed("throttle_up")
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	freeze = on
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO

func _physics_process(delta: float) -> void:
	if parked:
		return
	if _mouse_grace > 0.0:
		_mouse_grace -= delta
	if battery_pct <= 0.0:
		return
	_time += delta

	var raw_fwd: float = clampf(Input.get_axis("move_backward", "move_forward") + touch_move.y, -1.0, 1.0)
	var raw_str: float = clampf(Input.get_axis("move_left", "move_right") + touch_move.x, -1.0, 1.0)
	var fwd_in: float = _curve_input(raw_fwd)
	var str_in: float = _curve_input(raw_str)
	var yaw_in: float = _curve_input(Input.get_axis("yaw_right", "yaw_left"))
	_climb_held = _climb_held and Input.is_action_pressed("throttle_up")
	var thr_in: float = -Input.get_action_strength("throttle_down") if _climb_held else Input.get_axis("throttle_down", "throttle_up")
	if not is_mobile_device and (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_Z) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
		thr_in = -1.0

	var joy_l2: float = 0.0
	if not Input.get_connected_joypads().is_empty():
		var jid: int = Input.get_connected_joypads()[0]
		joy_l2 = Input.get_joy_axis(jid, JOY_AXIS_TRIGGER_LEFT)
		if Input.is_joy_button_pressed(jid, JOY_BUTTON_DPAD_UP):
			_gimbal_pitch = clampf(_gimbal_pitch + delta * 1.0, -1.15, 0.25)
		elif Input.is_joy_button_pressed(jid, JOY_BUTTON_DPAD_DOWN):
			_gimbal_pitch = clampf(_gimbal_pitch - delta * 1.0, -1.15, 0.25)
	thr_in = clampf(thr_in + touch_throttle + _scroll_alt_impulse - joy_l2, -1.0, 1.0)
	_scroll_alt_impulse = move_toward(_scroll_alt_impulse, 0.0, delta * 4.5)
	var boosting: bool = (Input.is_action_pressed("turbo_boost") or touch_boost) and (absf(fwd_in) > 0.08 or absf(str_in) > 0.08)

	var load_kg: float = carried_item.item_mass_kg if carried_item != null else 0.0
	mass = dry_mass_kg + load_kg

	# Porch Charging H-Pad Auto-Perch & Instant Liftoff
	var pad_xz: float = Vector2(global_position.x - spawn_transform.origin.x, global_position.z - spawn_transform.origin.z).length()
	if not is_perched:
		if pad_xz < 1.25 and global_position.y < 0.92 and thr_in < -0.15 and linear_velocity.length() < 3.0:
			is_perched = true
			linear_velocity = Vector3.ZERO
			pitch_rad = 0.0
			roll_rad = 0.0
	else:
		if thr_in > 0.15 or absf(fwd_in) > 0.12 or absf(str_in) > 0.12:
			is_perched = false

	if is_perched:
		var pad_pos := Vector3(spawn_transform.origin.x, 0.56, spawn_transform.origin.z)
		global_position = global_position.lerp(pad_pos, clampf(delta * 8.0, 0.0, 1.0))
		linear_velocity = Vector3.ZERO
		apply_central_force(Vector3.UP * 9.81 * mass)
		pitch_rad = lerpf(pitch_rad, 0.0, delta * 10.0)
		roll_rad = lerpf(roll_rad, 0.0, delta * 10.0)
		yaw_rad += yaw_in * yaw_rate_rad * delta
		gimbal_pivot.rotation = Vector3(_gimbal_pitch, yaw_rad, 0.0)
		visual_rig.rotation = Vector3(0.0, yaw_rad, 0.0)
		throttle_norm = 0.08
	elif not is_acro:
		_step_stabilized(delta, fwd_in, str_in, yaw_in, thr_in, boosting, load_kg)
	else:
		_step_acro(delta, fwd_in, str_in, yaw_in, thr_in, boosting)

	# Ground effect cushion + prop-wash dust plume
	var ground_y: float = HomesteadWorldBuilder.get_terrain_height(global_position.x, global_position.z)
	var agl: float = maxf(0.0, global_position.y - ground_y)
	agl_height = agl
	if agl < 0.75 and thr_in >= -0.05:
		apply_central_force(Vector3.UP * ((0.75 - agl) * 2.2 * mass))
	if _prop_wash != null:
		_prop_wash.emitting = (agl < 2.6)
		_prop_wash.global_position = Vector3(global_position.x, ground_y + 0.08, global_position.z)

	# Gentle crosswind force (never shoves player off-course uncontrollably)
	var wind_drag: float = 0.28 if (carried_item != null and carried_item.item_id == "tp") else 0.14
	apply_central_force(wind_vector * wind_drag * mass)

	if carried_item != null:
		_step_carried_payload(delta)
	_update_tp_ribbon(delta)
	_update_ballistic_drop_ring()

	# Rear LED reactive color (Emerald charging -> Gold target lock -> Cyan boost -> Red cruise)
	var led_col: Color = Color(0.25, 1.0, 0.58) if is_perched else (Color(1.0, 0.84, 0.22) if is_target_locked else (Color(0.22, 0.95, 1.0) if boosting else Color(1.0, 0.22, 0.16)))
	var led_energy: float = (3.4 + sin(_time * 6.0) * 1.4) if is_perched else ((4.6 + sin(_time * 20.0) * 1.2) if (boosting or is_target_locked) else 3.0)
	for lm: StandardMaterial3D in _rear_leds:
		lm.albedo_color = led_col
		lm.emission = led_col
		lm.emission_energy_multiplier = led_energy

	_place_chase_cam(delta)

	# Subtle FOV speed punch (gentle so it never feels disorienting)
	var spd: float = linear_velocity.length()
	var target_fov: float = base_fov + minf(8.0, spd * 0.55) + (5.0 if boosting else 0.0)
	fpv_cam.fov = lerpf(fpv_cam.fov, target_fov, delta * 5.5)
	chase_cam.fov = lerpf(chase_cam.fov, 72.0 + minf(8.0, spd * 0.45) + (4.5 if boosting else 0.0), delta * 5.5)

	_shake_amp = lerpf(_shake_amp, (0.006 if boosting else 0.0012 * minf(1.0, spd / 10.0)), delta * 8.0)
	fpv_cam.h_offset = sin(_time * 42.0) * _shake_amp
	fpv_cam.v_offset = cos(_time * 48.0) * _shake_amp

	# Battery & rapid pad recharge
	var on_pad: bool = is_perched or (pad_xz < 1.8 and agl < 1.8)
	if on_pad:
		battery_pct = minf(100.0, battery_pct + delta * (50.0 if is_perched else 28.0))
	else:
		var drain_mult: float = 0.65 if upgrade_lipo_6s else 1.0
		var drain: float = (battery_drain_base + throttle_norm * 0.24 + load_kg * 0.12 + (0.24 if boosting else 0.0)) * drain_mult * drain_scale * delta
		battery_pct = maxf(0.0, battery_pct - drain)
		if battery_pct <= 0.0:
			battery_depleted.emit()

	# RF RSSI & optical static shader
	var dist: float = global_position.distance_to(spawn_transform.origin)
	var shed_penalty: float = 0.0 if upgrade_crossfire else (20.0 if global_position.distance_to(Vector3(-10.0, 1.5, -22.0)) < 7.0 else 0.0)
	var dist_factor: float = 0.35 if upgrade_crossfire else 0.68
	rssi_dbm = -36.0 - dist * dist_factor - shed_penalty
	var static_amt: float = clampf((-rssi_dbm - 64.0) / 42.0, 0.0, 0.75)
	_update_optics_shader(static_amt)

func _step_stabilized(delta: float, fwd_in: float, str_in: float, yaw_in: float, thr_in: float, boosting: bool, load_kg: float) -> void:
	yaw_rad += yaw_in * yaw_rate_rad * delta

	var fwd_dir := Vector3(-sin(yaw_rad), 0.0, -cos(yaw_rad))
	var right_dir := Vector3(cos(yaw_rad), 0.0, -sin(yaw_rad))
	var lipo_spd: float = 1.15 if upgrade_lipo_6s else 1.0
	var speed_cap: float = (max_horiz_speed * lipo_spd * (boost_multiplier if boosting else 1.0)) / sqrt(mass / dry_mass_kg)
	var desired_vel := fwd_dir * (fwd_in * speed_cap) + right_dir * (str_in * speed_cap * 0.85)
	desired_vel.y = thr_in * climb_speed * lipo_spd

	# Crisp active air-braking when releasing stick/keys; smooth acceleration when pushing
	var has_horiz_in: bool = (absf(fwd_in) > 0.04 or absf(str_in) > 0.04)
	var horiz_gain: float = 4.6 if has_horiz_in else 7.8
	var vert_gain: float = 6.2 if absf(thr_in) > 0.04 else 8.5

	var vel_err := desired_vel - linear_velocity
	var force := Vector3(vel_err.x * horiz_gain, vel_err.y * vert_gain + 9.81, vel_err.z * horiz_gain) * mass
	apply_central_force(force)

	var tilt_rad: float = deg_to_rad(boost_tilt_deg if boosting else max_tilt_deg)
	pitch_rad = lerpf(pitch_rad, -fwd_in * tilt_rad, clampf(delta * 7.5, 0.0, 1.0))
	roll_rad = lerpf(roll_rad, -str_in * tilt_rad, clampf(delta * 7.5, 0.0, 1.0))

	# Smooth Chase Camera + Horizon-Stabilized FPV Gimbal (no dizzying camera lurch)
	gimbal_pivot.rotation = Vector3(_gimbal_pitch + pitch_rad * 0.22, yaw_rad, roll_rad * 0.18)
	visual_rig.rotation = Vector3(pitch_rad, yaw_rad, roll_rad)
	drop_cam.rotation = Vector3(-PI * 0.5, yaw_rad, 0.0)

	throttle_norm = clampf(0.40 + thr_in * 0.28 + Vector2(fwd_in, str_in).length() * 0.22 + load_kg * 0.08 + (0.20 if boosting else 0.0), 0.1, 1.0)

func _step_acro(delta: float, fwd_in: float, str_in: float, yaw_in: float, thr_in: float, boosting: bool) -> void:
	var local_torque := Vector3(-fwd_in * acro_pitch_rate, yaw_in * yaw_rate_rad, -str_in * acro_roll_rate)
	apply_torque(global_transform.basis * local_torque * mass * 2.0)

	var thr: float = clampf(0.48 + thr_in * 0.42 + (0.18 if boosting else 0.0), 0.05, 1.0)
	throttle_norm = thr
	apply_central_force(global_transform.basis.y * (mass * 9.81 * acro_thrust_ratio * thr))

	pitch_rad = rotation.x
	yaw_rad = rotation.y
	roll_rad = rotation.z
	gimbal_pivot.rotation = Vector3(_gimbal_pitch, 0.0, 0.0)
	visual_rig.rotation = Vector3.ZERO

## The chase camera swings round behind the drone. If something solid is in between it
## looks from higher up, and if that is blocked too (under the porch roof) it moves in.
func _place_chase_cam(delta: float) -> void:
	_chase_yaw = lerp_angle(_chase_yaw, yaw_rad, clampf(delta * 7.5, 0.0, 1.0))
	var behind := Basis(Vector3.UP, _chase_yaw)
	var want := Vector3.ZERO
	var space := get_world_3d().direct_space_state
	for offset: Vector3 in [CHASE_OFFSET, Vector3(0.0, 1.9, 2.1), Vector3(0.0, 2.6, 1.2)]:
		var eye := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + behind * offset, 1, [get_rid()])
		var hit := space.intersect_ray(eye)
		if hit.is_empty():
			want = offset
			break
		if want == Vector3.ZERO:
			want = offset * clampf((hit.position as Vector3).distance_to(eye.from) / eye.from.distance_to(eye.to) * 0.85, 0.3, 1.0)
	_chase_offset = _chase_offset.lerp(want, clampf(delta * 6.0, 0.0, 1.0))
	var down := atan2(_chase_offset.y, _chase_offset.z) - atan2(CHASE_OFFSET.y, CHASE_OFFSET.z)
	chase_pivot.global_transform = Transform3D(
		behind * Basis.from_euler(Vector3(clampf(_gimbal_pitch * 0.45, -0.45, 0.18) - down, 0.0, 0.0 if is_acro else roll_rad * 0.16)),
		global_position + behind * _chase_offset)

func _step_carried_payload(delta: float) -> void:
	var rest := Vector3(0.0, -winch_length, 0.0)
	var sway_scale: float = 0.40 if upgrade_gyro_winch else 0.78
	var spring := (rest - _pendulum_offset) * 26.0
	var inertia_pull := -linear_velocity * 0.065 * sway_scale
	var wind_pull := wind_vector * 0.045 * sway_scale
	_pendulum_vel += (spring + inertia_pull + wind_pull) * delta
	_pendulum_vel *= maxf(0.0, 1.0 - delta * 4.8)
	_pendulum_offset = (_pendulum_offset + _pendulum_vel * delta).normalized() * winch_length

	carried_item.global_position = global_position + _pendulum_offset
	carried_item.global_rotation = Vector3(pitch_rad * 0.55 * sway_scale, yaw_rad, roll_rad * 0.55 * sway_scale)

	var bank_deg: float = 0.0 if upgrade_gyro_winch else rad_to_deg(maxf(absf(pitch_rad), absf(roll_rad)))
	carried_item.tick_carried(delta, bank_deg, is_raining and not upgrade_waterproof)

## The loose end of the roll: it hangs, and streams out behind when the drone moves.
func _update_tp_ribbon(delta: float) -> void:
	if carried_item == null or carried_item.item_id != "tp":
		_tp_ribbon.visible = false
		return
	var anchor: Vector3 = carried_item.global_position
	if not _tp_ribbon.visible:
		_tp_ribbon.visible = true
		for i: int in TP_JOINTS: _tp_pts[i] = anchor + Vector3.DOWN * TP_STEP * i
	_tp_pts[0] = anchor
	for i: int in range(1, TP_JOINTS):
		var loose := float(i) / TP_JOINTS
		var flutter := Vector3(sin(_time * 9.0 - i * 0.8), 0.0, cos(_time * 7.0 - i * 0.9)) * 0.9 * loose
		var p := _tp_pts[i] + (wind_vector * 0.25 + flutter + Vector3.DOWN * 1.8) * delta
		var away := p - _tp_pts[i - 1]
		if away.length_squared() < 0.000001: away = Vector3.DOWN
		_tp_pts[i] = _tp_pts[i - 1] + away.normalized() * TP_STEP
	_draw_tp_ribbon()

func _draw_tp_ribbon() -> void:
	_tp_ribbon.global_transform = Transform3D(Basis.IDENTITY, _tp_pts[0])
	var paper := _tp_ribbon.mesh as ImmediateMesh
	paper.clear_surfaces()
	paper.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var across := global_transform.basis.x
	for i: int in TP_JOINTS:
		var run := _tp_pts[mini(i + 1, TP_JOINTS - 1)] - _tp_pts[maxi(i - 1, 0)]
		if run.length_squared() < 0.000001: run = Vector3.DOWN
		var side := across.rotated(run.normalized(), sin(_time * 5.0 - i * 0.7) * 0.5 * i / TP_JOINTS)
		side = side.slide(run.normalized())
		side = side.normalized() if side.length_squared() > 0.0001 else Vector3.RIGHT
		paper.surface_set_normal(run.normalized().cross(side))
		paper.surface_add_vertex(_tp_pts[i] - _tp_pts[0] - side * 0.05)
		paper.surface_set_normal(run.normalized().cross(side))
		paper.surface_add_vertex(_tp_pts[i] - _tp_pts[0] + side * 0.05)
	paper.surface_end()

func _update_ballistic_drop_ring() -> void:
	if _drop_ring == null:
		return
	if _lock_ping_cd > 0.0:
		_lock_ping_cd -= get_physics_process_delta_time()
	if carried_item == null:
		_drop_ring.visible = false
		_was_on_target = false
		is_target_locked = false
		return

	var p: Vector3 = carried_item.global_position
	var v: Vector3 = linear_velocity
	var land_pos: Vector3 = p
	for step: int in 24:
		var t: float = float(step + 1) * 0.08
		var test_p: Vector3 = p + v * t + Vector3(0.0, -4.905 * t * t, 0.0)
		var gy: float = HomesteadWorldBuilder.get_terrain_height(test_p.x, test_p.z)
		if test_p.y <= gy + 0.05:
			land_pos = Vector3(test_p.x, gy + 0.06, test_p.z)
			break
		land_pos = Vector3(test_p.x, maxf(gy + 0.06, test_p.y), test_p.z)

	_drop_ring.visible = true
	_drop_ring.global_position = land_pos
	var on_target: bool = Vector2(land_pos.x - drop_target.x, land_pos.z - drop_target.z).length() < drop_radius
	is_target_locked = on_target
	if on_target and not _was_on_target and _lock_ping_cd <= 0.0:
		_lock_ping_cd = 1.25
		drop_target_locked.emit()
	_was_on_target = on_target

	var col: Color = Color(UiLook.GOLD, 0.95) if on_target else Color(1.0, 1.0, 1.0, 0.55)
	_drop_ring_mat.albedo_color = col
	var s: float = (1.18 + sin(_time * 12.0) * 0.1) if on_target else 1.0
	_drop_ring.scale = Vector3(s, s, s)

func hook_item(item: PayloadItem) -> void:
	if carried_item != null:
		return
	carried_item = item
	carried_item.attach_to_drone()
	_pendulum_offset = Vector3(0.0, -winch_length, 0.0)
	_pendulum_vel = Vector3.ZERO
	_shake_amp = 0.014
	cargo_changed.emit(carried_item)

func release_cargo() -> PayloadItem:
	if carried_item == null:
		return null
	var released := carried_item
	carried_item = null
	var release_vel: Vector3 = linear_velocity
	# Smart Target-Lock Drop Assist: gentle nudge toward the drop zone when locked
	if is_target_locked:
		var to_t: Vector3 = drop_target - released.global_position
		var horiz_nudge := Vector3(to_t.x, 0.0, to_t.z) * 0.42
		release_vel = release_vel.lerp(Vector3(horiz_nudge.x, release_vel.y, horiz_nudge.z), 0.35)
	is_target_locked = false
	released.release_with_velocity(release_vel)
	cargo_changed.emit(null)
	return released

## The cargo is already gone (spilled or soaked): let go of nothing.
func lose_cargo() -> void:
	carried_item = null
	is_target_locked = false
	cargo_changed.emit(null)

func hide_optics() -> void:
	optics_rect.visible = nvg_on

func spin_props(delta: float, speed: float) -> void:
	for i in props.size():
		props[i].rotate_y(delta * speed * (1.0 if i % 2 == 0 else -1.0))

func reset_to_pad() -> void:
	if carried_item != null:
		carried_item.respawn_to_table()
		carried_item = null
		cargo_changed.emit(null)
	is_perched = false
	is_target_locked = false
	_was_on_target = false
	_scroll_alt_impulse = 0.0
	_pendulum_offset = Vector3(0.0, -winch_length, 0.0)
	_pendulum_vel = Vector3.ZERO
	global_transform = spawn_transform
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	yaw_rad = 0.0
	_chase_yaw = 0.0
	_chase_offset = CHASE_OFFSET
	pitch_rad = 0.0
	roll_rad = 0.0
	_gimbal_pitch = -0.14

func _update_optics_shader(static_amt: float) -> void:
	var mat := optics_rect.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("static_intensity", static_amt)
	mat.set_shader_parameter("nvg_amount", 1.0 if nvg_on else 0.0)
