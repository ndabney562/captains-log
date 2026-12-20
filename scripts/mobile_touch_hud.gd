extends CanvasLayer
class_name MobileTouchHud

## Dual-Thumb FPV Touch Controller for iOS / Android (also toggleable on Desktop with G)
## - Left dynamic/anchored virtual joystick: Forward / Back / Strafe Left / Right
## - Right screen drag zone: Smooth Yaw & Gimbal Pitch look
## - Right-thumb dark-glass buttons: UP, DOWN, TURBO, DROP (pulses gold on target lock), CAM, RESET, PAUSE

var drone: DroneController
var enabled_ui: bool = false

var _root: Control
var _stick_base: Control
var _stick_nub: Control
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
var _stick_radius: float = 78.0
var _up_held: bool = false
var _down_held: bool = false
var _turbo_held: bool = false
var _target_locked: bool = false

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
		drone.drop_target_locked.connect(func() -> void: _target_locked = true)
		drone.cargo_changed.connect(func(item: PayloadItem) -> void:
			if item == null:
				_target_locked = false
		)

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "TouchRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# Left virtual stick visual ring + nub (anchored bottom-left with safe-area margin)
	_stick_base = Panel.new()
	_stick_base.anchor_left = 0.0
	_stick_base.anchor_right = 0.0
	_stick_base.anchor_top = 1.0
	_stick_base.anchor_bottom = 1.0
	_stick_base.offset_left = 54.0
	_stick_base.offset_top = -238.0
	_stick_base.offset_right = 234.0
	_stick_base.offset_bottom = -58.0
	_stick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_base.add_theme_stylebox_override("panel", _make_circle_style(Color(0.06, 0.09, 0.13, 0.45), Color(0.32, 0.92, 1.0, 0.42), 90))
	_root.add_child(_stick_base)

	_stick_nub = Panel.new()
	_stick_nub.size = Vector2(68.0, 68.0)
	_stick_nub.position = Vector2(56.0, 56.0)
	_stick_nub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_nub.add_theme_stylebox_override("panel", _make_circle_style(Color(0.28, 0.90, 1.0, 0.72), Color(0.88, 0.98, 1.0, 0.85), 34))
	_stick_base.add_child(_stick_nub)

	var stick_lbl := Label.new()
	stick_lbl.text = "MOVE"
	stick_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stick_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	stick_lbl.offset_top = -24.0
	stick_lbl.add_theme_font_size_override("font_size", 11)
	stick_lbl.add_theme_color_override("font_color", Color(0.82, 0.92, 0.98, 0.65))
	stick_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stick_base.add_child(stick_lbl)

	# Right-thumb altitude & action cluster (anchored bottom-right)
	_btn_up = _make_hold_btn("▲ UP", Vector2(-156.0, -252.0), Vector2(104.0, 66.0), Color(0.25, 0.85, 1.0))
	_btn_up.button_down.connect(func() -> void: _up_held = true)
	_btn_up.button_up.connect(func() -> void: _up_held = false)
	_root.add_child(_btn_up)

	_btn_down = _make_hold_btn("▼ DOWN", Vector2(-156.0, -174.0), Vector2(104.0, 66.0), Color(0.25, 0.85, 1.0))
	_btn_down.button_down.connect(func() -> void: _down_held = true)
	_btn_down.button_up.connect(func() -> void: _down_held = false)
	_root.add_child(_btn_down)

	_btn_turbo = _make_hold_btn("TURBO", Vector2(-276.0, -174.0), Vector2(106.0, 66.0), Color(1.0, 0.62, 0.18))
	_btn_turbo.button_down.connect(func() -> void: _turbo_held = true)
	_btn_turbo.button_up.connect(func() -> void: _turbo_held = false)
	_root.add_child(_btn_turbo)

	_btn_drop = _make_hold_btn("DROP", Vector2(-276.0, -258.0), Vector2(106.0, 72.0), Color(0.32, 1.0, 0.68))
	_btn_drop.pressed.connect(func() -> void:
		if drone != null and drone.carried_item != null:
			drone.release_cargo()
	)
	_root.add_child(_btn_drop)

	# Top-right compact utility chips (CAM, RESET, MENU)
	_btn_cam = _make_top_chip("CAM", -262.0)
	_btn_cam.pressed.connect(func() -> void:
		if drone != null:
			drone.cycle_camera_mode()
	)
	_root.add_child(_btn_cam)

	_btn_reset = _make_top_chip("PAD", -180.0)
	_btn_reset.pressed.connect(func() -> void:
		if drone != null:
			drone.reset_to_pad()
	)
	_root.add_child(_btn_reset)

	_btn_pause = _make_top_chip("MENU", -98.0)
	_btn_pause.pressed.connect(func() -> void:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.pressed = true
		Input.parse_input_event(ev)
	)
	_root.add_child(_btn_pause)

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
	var normal := _make_circle_style(Color(0.06, 0.09, 0.14, 0.62), Color(accent.r, accent.g, accent.b, 0.65), 18)
	var pressed := _make_circle_style(Color(accent.r, accent.g, accent.b, 0.45), accent, 18)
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
	b.offset_top = 18.0
	b.offset_right = left_off + 74.0
	b.offset_bottom = 52.0
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	var normal := _make_circle_style(Color(0.06, 0.09, 0.14, 0.58), Color(0.75, 0.85, 0.95, 0.35), 12)
	var pressed := _make_circle_style(Color(0.25, 0.82, 1.0, 0.45), Color(0.45, 0.92, 1.0), 12)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", normal)
	b.add_theme_stylebox_override("pressed", pressed)
	return b

func _sync_visibility() -> void:
	if _root != null:
		_root.visible = enabled_ui and not get_tree().paused

func _input(event: InputEvent) -> void:
	# Allow desktop preview toggle with G key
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
			# Left half -> Virtual movement stick (unless already captured)
			if te.position.x < vp_size.x * 0.46 and _stick_touch_id == -1:
				_stick_touch_id = te.index
				_stick_center = _stick_base.global_position + _stick_base.size * 0.5
				_update_stick(te.position)
			# Right half outside bottom action buttons -> Touch-Look camera steering
			elif te.position.x >= vp_size.x * 0.46 and _look_touch_id == -1:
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
	_stick_nub.position = (_stick_base.size - _stick_nub.size) * 0.5 + delta
	if drone != null:
		drone.touch_move = Vector2(norm.x, -norm.y)

func _reset_stick() -> void:
	_stick_nub.position = (_stick_base.size - _stick_nub.size) * 0.5
	if drone != null:
		drone.touch_move = Vector2.ZERO

func _process(_delta: float) -> void:
	_sync_visibility()
	if not enabled_ui or drone == null:
		return
	drone.touch_throttle = (1.0 if _up_held else 0.0) - (1.0 if _down_held else 0.0)
	drone.touch_boost = _turbo_held
	if _btn_drop != null:
		var has_cargo: bool = (drone.carried_item != null)
		_btn_drop.disabled = not has_cargo
		_btn_drop.modulate = Color(1.0, 0.90, 0.35, 1.0) if (has_cargo and _target_locked) else (Color(0.55, 1.0, 0.78, 1.0) if has_cargo else Color(1.0, 1.0, 1.0, 0.38))
