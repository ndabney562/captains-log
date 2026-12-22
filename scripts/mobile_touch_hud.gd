extends CanvasLayer
class_name MobileTouchHud

## Thumb controls for phones and tablets (G shows them on a desktop too). The left thumb flies, a drag on the
## right half looks around. Sizes are UiLook points. Pause lives on the main screen.

var drone: DroneController
var enabled_ui: bool = false

const STICK := 116.0
const NUB := 50.0

var _root: Control
var _stick_base: Panel
var _stick_nub: Panel
var _btn_up: Button
var _btn_down: Button
var _btn_turbo: Button
var _btn_drop: Button

var _stick_touch_id: int = -1
var _look_touch_id: int = -1
var _stick_center: Vector2 = Vector2.ZERO
var _stick_radius: float = 50.0
var _up_held: bool = false
var _down_held: bool = false
var _turbo_held: bool = false
var _forced := false

func _pick() -> void:
	enabled_ui = UiLook.by_touch() and Input.get_connected_joypads().is_empty()

## A laptop with a touchscreen starts with the keys and gets the buttons when it is touched.
func _touched() -> void:
	enabled_ui = true
	if drone != null: drone._set_mouse_capture(false)
	var md := get_node_or_null("../../MissionDirector") as MissionDirector
	if md != null: md.hud.touch = true
	_sync_visibility()

func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pick()
	Input.joy_connection_changed.connect(func(_id: int, _connected: bool) -> void:
		_pick()
		_sync_visibility())
	_build_ui()
	_sync_visibility()

func bind_drone(d: DroneController) -> void:
	drone = d

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "TouchRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_stick_base = _ring(STICK, Color(0, 0, 0, 0.13), Color(1, 1, 1, 0.63))
	_root.add_child(_stick_base)
	_stick_nub = _ring(NUB, Color(1, 1, 1, 0.75), Color.TRANSPARENT)
	_stick_base.add_child(_stick_nub)

	# Up and down share one pill.
	_btn_up = _button("", Vector2(-100, -236), Vector2(56, 56), false)
	_btn_down = _button("", Vector2(-100, -180), Vector2(56, 56), false)
	_shape(_btn_up, 28, 0)
	_shape(_btn_down, 0, 28)
	for b: Button in [_btn_up, _btn_down]:
		var mark := Polygon2D.new()
		var d := -1.0 if b == _btn_up else 1.0
		mark.polygon = PackedVector2Array([Vector2(28, 28 + 7 * d), Vector2(19, 28 - 5 * d), Vector2(37, 28 - 5 * d)])
		b.add_child(mark)
	_btn_up.button_down.connect(func() -> void: _up_held = true)
	_btn_up.button_up.connect(func() -> void: _up_held = false)
	_btn_down.button_down.connect(func() -> void: _down_held = true)
	_btn_down.button_up.connect(func() -> void: _down_held = false)
	_btn_turbo = _button("Boost", Vector2(-200, -102), Vector2(76, 76), false)
	_btn_turbo.button_down.connect(func() -> void: _turbo_held = true)
	_btn_turbo.button_up.connect(func() -> void: _turbo_held = false)
	_btn_drop = _button("Drop", Vector2(-110, -110), Vector2(76, 76), true)
	_btn_drop.pressed.connect(func() -> void:
		if drone != null and drone.carried_item != null:
			drone.release_cargo()
	)
	_position_rest_stick.call_deferred()

func _position_rest_stick() -> void:
	if _stick_touch_id == -1:
		_stick_base.position = Vector2(36.0, get_viewport().get_visible_rect().size.y - 28.0 - STICK)
		_stick_nub.position = (_stick_base.size - _stick_nub.size) * 0.5

func _ring(size: float, fill: Color, edge: Color) -> Panel:
	var p := Panel.new()
	p.size = Vector2(size, size)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", UiLook.box(fill, int(size * 0.5), edge))
	return p

func _button(label: String, from_corner: Vector2, size: Vector2, gold: bool) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	b.offset_left = from_corner.x
	b.offset_top = from_corner.y
	b.offset_right = from_corner.x + size.x
	b.offset_bottom = from_corner.y + size.y
	b.add_theme_font_override("font", UiLook.bold_font())
	b.add_theme_font_size_override("font_size", 15)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, UiLook.ON_GOLD if gold else UiLook.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	var r := int(size.x * 0.5)
	var fill := UiLook.GOLD if gold else Color(0, 0, 0, 0.4)
	var edge := UiLook.GOLD if gold else Color(1, 1, 1, 0.69)
	for state in ["normal", "hover"]: b.add_theme_stylebox_override(state, UiLook.box(fill, r, edge))
	b.add_theme_stylebox_override("pressed", UiLook.box(Color("e0a02c") if gold else Color(1, 1, 1, 0.3), r, edge))
	b.add_theme_stylebox_override("disabled", UiLook.box(Color(0, 0, 0, 0.25), r, Color(1, 1, 1, 0.3)))
	_root.add_child(b)
	return b

func _shape(b: Button, top: int, bottom: int) -> void:
	for state in ["normal", "hover", "pressed"]:
		var s: StyleBoxFlat = b.get_theme_stylebox(state)
		s.corner_radius_top_left = top
		s.corner_radius_top_right = top
		s.corner_radius_bottom_left = bottom
		s.corner_radius_bottom_right = bottom
		if top == 0: s.border_width_top = 0
		else: s.border_width_bottom = 0

## For looking at the controls without a yard around them.
func force_show(on: bool) -> void:
	_forced = true
	_root.visible = on

func _sync_visibility() -> void:
	if _root == null or _forced:
		return
	var md := get_node_or_null("../../MissionDirector") as MissionDirector
	var show_it := enabled_ui and not get_tree().paused and (md == null or md.phase == "flying")
	if _root.visible and not show_it:
		_let_go()
	_root.visible = show_it

## Nothing stays held down when the controls go away under the thumbs.
func _let_go() -> void:
	_stick_touch_id = -1
	_look_touch_id = -1
	_up_held = false
	_down_held = false
	_turbo_held = false
	_reset_stick()
	if drone != null:
		drone.touch_throttle = 0.0
		drone.touch_boost = false

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G:
		enabled_ui = not enabled_ui
		_sync_visibility()
		return

	if event is InputEventScreenTouch and event.pressed and not enabled_ui and Input.get_connected_joypads().is_empty():
		_touched()
	if not enabled_ui or not _root.visible or drone == null:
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
			var moved := de.screen_relative * UiLook.look_scale(get_window())
			drone.apply_touch_look(moved.x, moved.y)

func _is_over_buttons(pos: Vector2) -> bool:
	for b: Button in [_btn_up, _btn_down, _btn_turbo, _btn_drop]:
		if b.get_global_rect().has_point(pos):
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
	if not enabled_ui or drone == null or not _root.visible:
		return
	if _stick_touch_id == -1:
		_position_rest_stick()
	drone.touch_throttle = (1.0 if _up_held else 0.0) - (1.0 if _down_held else 0.0)
	drone.touch_boost = _turbo_held
	_btn_drop.disabled = drone.carried_item == null
