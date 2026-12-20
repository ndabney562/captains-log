extends CanvasLayer
class_name MobileTouchHud

## v0.6.0 Ergonomic Dual-Thumb Touch Controller for iOS / Android / Mobile Safari
## (Also toggleable on Desktop with G)
## - Floating left thumbstick: snaps wherever your left thumb lands, 10% deadzone
## - Smooth right-half drag: Retina-normalized yaw & gimbal pitch
## - Clean ergonomic right-thumb action cluster with prominent glowing DROP button
## - Compact top-right chips (CAM, PAD, MENU) clear of all HUD panels

var drone: DroneController
var enabled_ui: bool = false

var _root: Control
var _stick_base: Panel
var _stick_nub: Panel
var _btn_up: Button
var _btn_down: Button
var _btn_turbo: Button
var _btn_drop: Button
var _btn_cam: Button
var _btn_reset: Button
var _btn_pause: Button

var _stick_touch_id: int = -1
var _look_touch_id: int = -1
var _stick_center: Vector2 = Vector2.ZERO
var _stick_rest_pos: Vector2 = Vector2.ZERO
var _stick_radius: float = 72.0
var _up_held: bool = false
var _down_held: bool = false
var _turbo_held: bool = false

func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	var on_mobile: bool = OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("web_ios") or OS.has_feature("web_android")
	enabled_ui = on_mobile and Input.get_connected_joypads().is_empty()
	Input.joy_connection_changed.connect(func(_id: int, _connected: bool) -> void:
		if OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("web_ios") or OS.has_feature("web_android"):
			enabled_ui = Input.get_connected_joypads().is_empty()
			_sync_visibility()
	)
	_build_ui()
	_sync_visibility()

func bind_drone(d: DroneController) -> void:
	drone = d
	if drone != null:
		drone.camera_mode_changed.connect(func(mode_name: String) -> void:
			if _btn_cam != null:
				_btn_cam.text = mode_name
		)

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "TouchRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Floating left thumbstick (rests bottom-left, snaps to thumb on touch)
	_stick_base = Panel.new()
	_stick_base.size = Vector2(168.0, 168.0)
	_stick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_base.add_theme_stylebox_override("panel", _make_circle_style(Color(0.05, 0.08, 0.13, 0.42), Color(0.96, 0.68, 0.20, 0.48), 84))
	_root.add_child(_stick_base)

	_stick_nub = Panel.new()
	_stick_nub.size = Vector2(64.0, 64.0)
	_stick_nub.position = Vector2(52.0, 52.0)
	_stick_nub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_nub.add_theme_stylebox_override("panel", _make_circle_style(Color(0.98, 0.72, 0.24, 0.76), Color(1.0, 0.94, 0.80, 0.90), 32))
	_stick_base.add_child(_stick_nub)

	var stick_lbl := Label.new()
	stick_lbl.text = "FLY"
	stick_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stick_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	stick_lbl.offset_top = -22.0
	stick_lbl.add_theme_font_size_override("font_size", 11)
	stick_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84, 0.65))
	stick_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_base.add_child(stick_lbl)

	# Right-thumb ergonomic cluster (bottom-right with generous safe-area margin)
	_btn_up = _make_hold_btn("▲ UP", Vector2(-132.0, -228.0), Vector2(96.0, 66.0), Color(0.32, 0.86, 1.0))
	_btn_up.button_down.connect(func() -> void: _up_held = true)
	_btn_up.button_up.connect(func() -> void: _up_held = false)
	_root.add_child(_btn_up)

	_btn_down = _make_hold_btn("▼ DN", Vector2(-132.0, -148.0), Vector2(96.0, 66.0), Color(0.32, 0.86, 1.0))
	_btn_down.button_down.connect(func() -> void: _down_held = true)
	_btn_down.button_up.connect(func() -> void: _down_held = false)
	_root.add_child(_btn_down)

	_btn_turbo = _make_hold_btn("BOOST", Vector2(-248.0, -148.0), Vector2(102.0, 66.0), Color(1.0, 0.64, 0.16))
	_btn_turbo.button_down.connect(func() -> void: _turbo_held = true)
	_btn_turbo.button_up.connect(func() -> void: _turbo_held = false)
	_root.add_child(_btn_turbo)

	_btn_drop = _make_hold_btn("DROP", Vector2(-248.0, -234.0), Vector2(102.0, 72.0), Color(0.28, 0.96, 0.64))
	_btn_drop.pressed.connect(func() -> void:
		if drone != null and drone.carried_item != null:
			drone.release_cargo()
	)
	_root.add_child(_btn_drop)

	# Compact top-right utility pills (completely clear of top-center objective & top-left score)
	_btn_cam = _make_top_chip("CHASE", -244.0)
	_btn_cam.pressed.connect(func() -> void:
		if drone != null:
			drone.cycle_camera_mode()
	)
	_root.add_child(_btn_cam)

	_btn_reset = _make_top_chip("PAD", -164.0)
	_btn_reset.pressed.connect(func() -> void:
		if drone != null:
			drone.reset_to_pad()
	)
	_root.add_child(_btn_reset)

	_btn_pause = _make_top_chip("MENU", -84.0)
	_btn_pause.pressed.connect(func() -> void:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.pressed = true
		Input.parse_input_event(ev)
	)
	_root.add_child(_btn_pause)

	call_deferred("_position_rest_stick")

func _position_rest_stick() -> void:
	var vp: Vector2 = get_viewport().get_visible_rect().size
	_stick_rest_pos = Vector2(44.0, vp.y - 216.0)
	if _stick_touch_id == -1 and _stick_base != null:
		_stick_base.position = _stick_rest_pos
		_stick_nub.position = (_stick_base.size - _stick_nub.size) * 0.5

func _make_circle_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	return sb

func _make_hold_btn(label: String, offset_pos: Vector2, sz: Vector2, accent: Color) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = offset_pos.x
	b.offset_top = offset_pos.y
	b.offset_right = offset_pos.x + sz.x
	b.offset_bottom = offset_pos.y + sz.y
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	var normal := _make_circle_style(Color(0.05, 0.08, 0.13, 0.62), Color(accent.r, accent.g, accent.b, 0.68), 18)
	var pressed := _make_circle_style(Color(accent.r, accent.g, accent.b, 0.48), accent, 18)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", pressed)
	return b

func _make_top_chip(label: String, left_off: float) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 0.0
	b.anchor_bottom = 0.0
	b.offset_left = left_off
	b.offset_top = 14.0
	b.offset_right = left_off + 72.0
	b.offset_bottom = 46.0
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	var normal := _make_circle_style(Color(0.05, 0.08, 0.13, 0.64), Color(0.75, 0.85, 0.95, 0.35), 11)
	var pressed := _make_circle_style(Color(0.96, 0.68, 0.20, 0.45), Color(1.0, 0.80, 0.35), 11)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", pressed)
	return b

func _sync_visibility() -> void:
	if _root != null:
		var in_throne: bool = false
		var md := get_node_or_null("../../MissionDirector") as MissionDirector
		if md != null and md.throne != null:
			in_throne = md.throne.is_active
		_root.visible = enabled_ui and not get_tree().paused and not in_throne

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G:
		enabled_ui = not enabled_ui
		_sync_visibility()
		return

	if not enabled_ui or get_tree().paused or drone == null:
		return

	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event as InputEventScreenTouch
		if te.pressed:
			# Floating left thumbstick anywhere in the lower-left 45% of screen
			if te.position.x < vp_size.x * 0.45 and te.position.y > vp_size.y * 0.22 and _stick_touch_id == -1:
				_stick_touch_id = te.index
				var half: Vector2 = _stick_base.size * 0.5
				var clamped_c := Vector2(
					clampf(te.position.x, half.x + 12.0, vp_size.x * 0.42),
					clampf(te.position.y, vp_size.y * 0.35, vp_size.y - half.y - 12.0)
				)
				_stick_center = clamped_c
				_stick_base.position = clamped_c - half
				_update_stick(te.position)
			elif te.position.x >= vp_size.x * 0.45 and _look_touch_id == -1:
				if not _is_over_buttons(te.position):
					_look_touch_id = te.index
		else:
			if te.index == _stick_touch_id:
				_stick_touch_id = -1
				_reset_stick()
			elif te.index == _look_touch_id:
				_look_touch_id = -1

	elif event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event as InputEventScreenDrag
		if de.index == _stick_touch_id:
			_update_stick(de.position)
		elif de.index == _look_touch_id:
			drone.apply_touch_look(de.relative.x, de.relative.y)

func _is_over_buttons(pos: Vector2) -> bool:
	for b: Button in [_btn_up, _btn_down, _btn_turbo, _btn_drop, _btn_cam, _btn_reset, _btn_pause]:
		if b != null and b.get_global_rect().has_point(pos):
			return true
	return false

func _update_stick(pos: Vector2) -> void:
	var delta: Vector2 = pos - _stick_center
	if delta.length() > _stick_radius:
		delta = delta.normalized() * _stick_radius
	var norm: Vector2 = delta / _stick_radius
	if norm.length() < 0.10:
		norm = Vector2.ZERO
	_stick_nub.position = (_stick_base.size - _stick_nub.size) * 0.5 + delta
	if drone != null:
		drone.touch_move = Vector2(norm.x, -norm.y)

func _reset_stick() -> void:
	_position_rest_stick()
	if drone != null:
		drone.touch_move = Vector2.ZERO

func _process(_delta: float) -> void:
	_sync_visibility()
	if not enabled_ui or drone == null:
		return
	if _stick_touch_id == -1:
		_position_rest_stick()
	drone.touch_throttle = (1.0 if _up_held else 0.0) - (1.0 if _down_held else 0.0)
	drone.touch_boost = _turbo_held
	if _btn_drop != null:
		var has_cargo: bool = (drone.carried_item != null)
		_btn_drop.disabled = not has_cargo
		_btn_drop.text = "DROP!" if (has_cargo and drone.is_target_locked) else "DROP"
		_btn_drop.modulate = Color(1.0, 0.90, 0.30, 1.0) if (has_cargo and drone.is_target_locked) else (Color(0.55, 1.0, 0.78, 1.0) if has_cargo else Color(1.0, 1.0, 1.0, 0.35))
