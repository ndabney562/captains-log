extends CanvasLayer
class_name FPVHud
## Every screen of the game. MissionDirector tells it what is going on; it answers with the player's choices.
## The look comes from UiLook: the full picture, few words, one gold thing to press.

signal chapter_chosen(i: int)
signal rush_chosen()
signal daily_chosen()
signal endless_chosen()
signal log_closed()
signal retry_chosen()
signal next_chosen()
signal upgrade_chosen(i: int)
signal title_chosen()
signal launch_pressed()
signal flight_resumed()
signal home_pressed()
signal camera_pressed()
signal door_pressed()
signal reply_pressed(i: int)
signal push_changed(down: bool)
signal brace_pressed()
signal settings_changed()
signal sound_moved()

const EDGE := 28.0
const LINE_SECONDS := 4.2
## Presses this soon after a page opens were meant for the game underneath.
const PAGE_GUARD_MS := 350

var upgrades: UpgradeManager
## Phones and tablets: no key names on the buttons.
var touch := false
var page_name := ""

var _view: Control
var _play: Control
var _flight: Control
var _outhouse: Control
var _page: Control
var _page_again: Callable
var _page_opened_ms := 0
var _paused_page := false

var _goal: RichTextLabel
var _line: Label
var _line_left := 0.0
var _tip_box: PanelContainer
var _tip: Label
var _challenge_label: Label
var _flight_low: VBoxContainer
var _meters: VBoxContainer
var _bars := {}
var _arrow: Polygon2D
var _pause_btn: Button
var _start_btn: Button
var _rush_label: Label
var _push_btn: Button
var _brace_btn: Button
var _action_row: HBoxContainer
var _cause_box: PanelContainer
var _cause_label: Label
var _strain: ProgressBar
var _strain_mark: Label
var _why: Label
var _launch_btn: Button
var _knock_box: VBoxContainer
var _knock_text: Label
var _knock_bar: ProgressBar
var _door_btn: Button
var _text_box: PanelContainer
var _text_from: Label
var _text_body: Label
var _text_bar: ProgressBar
var _reply_btns: Array[Button] = []
var _goal_pos := Vector3.ZERO
var _phase := ""
var _state := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch = UiLook.by_touch()
	get_window().size_changed.connect(_refit)
	UiLook.fit(get_window())
	_build()

func _refit() -> void:
	UiLook.fit(get_window())
	_rebuild.call_deferred()

## Sizes follow the window, so a turned phone gets its screens laid out again.
func _rebuild() -> void:
	push_changed.emit(false) # the old button goes away without saying it was let go
	var again := _page_again
	_build()
	if again.is_valid(): again.call()
	if not _state.is_empty(): update_telemetry(_state)

func _screen() -> Vector2:
	return get_viewport().get_visible_rect().size

func _build() -> void:
	if _view != null: _view.queue_free()
	_view = _full(self)
	_play = _full(_view)
	_flight = _full(_play)
	_outhouse = _full(_play)
	_page = null
	_build_shared()
	_build_flight()
	_build_outhouse()
	_play.visible = _phase in ["outhouse", "flying"]

func _full(parent: Node) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	return c

func _key(label: String, key: String) -> String:
	return label if touch else "%s   %s" % [label, key]

# ---- while playing --------------------------------------------------------------------------------------------

func _build_shared() -> void:
	_meters = UiLook.column(6)
	_meters.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_meters.offset_left = -EDGE - 150
	_meters.offset_right = -EDGE
	_meters.offset_top = 20
	_play.add_child(_meters)
	for m in [["dignity", "Dignity", UiLook.WHITE], ["suspicion", "Suspicion", UiLook.ALERT], ["relief", "Relief", UiLook.GOLD], ["battery", "Battery", UiLook.ALERT]]:
		var v := UiLook.column(4)
		var l := UiLook.words(m[1], 16, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiLook.shadow(l)
		v.add_child(l)
		var b := UiLook.bar(150, m[2])
		v.add_child(b)
		_meters.add_child(v)
		_bars[m[0]] = [v, b]

	_pause_btn = UiLook.row("II", 17, true)
	_pause_btn.name = "PauseButton"
	_pause_btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	_pause_btn.add_theme_constant_override("outline_size", 6)
	_pause_btn.custom_minimum_size = Vector2(48, 48)
	_pause_btn.tooltip_text = "Pause"
	_pause_btn.focus_mode = Control.FOCUS_NONE
	_pause_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_pause_btn.offset_left = -EDGE - 150 - 64
	_pause_btn.offset_right = _pause_btn.offset_left + 48
	_pause_btn.offset_top = 8
	_pause_btn.pressed.connect(show_pause)
	_play.add_child(_pause_btn)

func _wide() -> bool:
	return _screen().x > _screen().y

func _build_flight() -> void:
	# The line and the goal stand on each other, between the thumbs: the stick on one side, Drop on the other.
	var w := minf(484, _screen().x - (368.0 if _wide() else 2 * EDGE))
	var low := UiLook.column(8)
	_flight_low = low
	low.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	low.offset_left = -w * 0.5 - (20 if _wide() else 0)
	low.offset_right = w * 0.5 - (20 if _wide() else 0)
	if _wide():
		low.grow_vertical = Control.GROW_DIRECTION_BEGIN
		low.offset_bottom = -30
	else:  # held upright the drone is in the middle, so the words go in the sky
		low.set_anchors_preset(Control.PRESET_CENTER_TOP)
		low.offset_left = -w * 0.5
		low.offset_right = w * 0.5
		low.offset_top = 212
	_flight.add_child(low)
	_line = UiLook.wrapped("", 18, w)
	UiLook.shadow(_line)
	_goal = UiLook.starred(22)
	for l: Control in ([_line, _goal] if _wide() else [_goal, _line]): low.add_child(l)

	_tip_box = PanelContainer.new()
	_tip_box.add_theme_stylebox_override("panel", UiLook.box(UiLook.DARK, 0, Color.TRANSPARENT, Vector2(14, 9)))
	_tip_box.position = Vector2(EDGE, 22 if _wide() else 126)
	_tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tip_col := UiLook.column(4)
	_tip = UiLook.wrapped("", 17, 222)
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tip_col.add_child(_tip)
	_challenge_label = UiLook.wrapped("", 14, 222, true, UiLook.GOLD)
	_challenge_label.name = "ChallengeLabel"
	_challenge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_challenge_label.visible = false
	tip_col.add_child(_challenge_label)
	_tip_box.add_child(tip_col)
	_flight.add_child(_tip_box)

	_rush_label = UiLook.title("", 54, UiLook.WHITE)
	UiLook.shadow(_rush_label)
	_rush_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rush_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_rush_label.offset_top = 8 if _wide() else 64
	_flight.add_child(_rush_label)

	_arrow = Polygon2D.new()
	_arrow.polygon = PackedVector2Array([Vector2(12, 0), Vector2(-7, -9), Vector2(-3, 0), Vector2(-7, 9)])
	_flight.add_child(_arrow)

func _build_outhouse() -> void:
	var mid := UiLook.column(10)
	mid.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	mid.grow_horizontal = Control.GROW_DIRECTION_BOTH
	mid.grow_vertical = Control.GROW_DIRECTION_BEGIN
	mid.offset_bottom = -26
	_outhouse.add_child(mid)
	_strain_mark = UiLook.wrapped("", 17, minf(560, _screen().x - 2 * EDGE))
	UiLook.shadow(_strain_mark)
	mid.add_child(_strain_mark)
	_strain = UiLook.bar(260)
	_strain.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_strain.custom_minimum_size.y = 8
	# The steady stretch, where pushing goes fastest.
	var steady := ColorRect.new()
	steady.color = Color(UiLook.GOLD, 0.9)
	steady.anchor_left = 0.35
	steady.anchor_right = 0.78
	steady.anchor_bottom = 1.0
	steady.show_behind_parent = true
	steady.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strain.add_child(steady)
	mid.add_child(_strain)

	_action_row = HBoxContainer.new()
	_action_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_action_row.add_theme_constant_override("separation", 10)
	_push_btn = UiLook.gold(_key("Push", "Space"), 22)
	_push_btn.name = "PushButton"
	_push_btn.focus_mode = Control.FOCUS_NONE
	_push_btn.custom_minimum_size = Vector2(165, 56)
	_push_btn.button_down.connect(func() -> void: push_changed.emit(true))
	_push_btn.button_up.connect(func() -> void: push_changed.emit(false))
	_action_row.add_child(_push_btn)
	_brace_btn = UiLook.outlined(_key("Brace", "B"), 20)
	_brace_btn.name = "BraceButton"
	_brace_btn.focus_mode = Control.FOCUS_NONE
	_brace_btn.custom_minimum_size = Vector2(145, 56)
	_brace_btn.pressed.connect(func() -> void: brace_pressed.emit())
	_action_row.add_child(_brace_btn)
	mid.add_child(_action_row)

	_cause_box = PanelContainer.new()
	_cause_box.add_theme_stylebox_override("panel", UiLook.box(UiLook.DARK, 0, Color.TRANSPARENT, Vector2(14, 9)))
	_cause_box.position = Vector2(EDGE, 22 if _wide() else 126)
	_cause_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cause_box.visible = false
	_cause_label = UiLook.wrapped("", 16, 222)
	_cause_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_cause_box.add_child(_cause_label)
	_outhouse.add_child(_cause_box)

	_why = UiLook.wrapped("", 21, minf(560, _screen().x - 2 * EDGE))
	UiLook.shadow(_why)
	mid.add_child(_why)
	_launch_btn = UiLook.gold(_key("Launch the drone", "F"), 22)
	_launch_btn.name = "LaunchButton"
	_launch_btn.focus_mode = Control.FOCUS_NONE
	_launch_btn.pressed.connect(func() -> void: launch_pressed.emit())
	mid.add_child(_launch_btn)

	_knock_box = UiLook.column(10)
	_knock_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_knock_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_knock_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_knock_box.offset_bottom = -26
	_outhouse.add_child(_knock_box)
	_knock_text = UiLook.wrapped("", 21, minf(520, _screen().x - 2 * EDGE))
	UiLook.shadow(_knock_text)
	_knock_box.add_child(_knock_text)
	_knock_bar = UiLook.bar(260, UiLook.ALERT)
	_knock_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_knock_box.add_child(_knock_bar)
	_door_btn = UiLook.gold(_key("Hold the door", "K"), 22)
	_door_btn.name = "DoorButton"
	_door_btn.focus_mode = Control.FOCUS_NONE
	_door_btn.custom_minimum_size.y = 56
	_door_btn.pressed.connect(func() -> void: door_pressed.emit())
	_knock_box.add_child(_door_btn)

	_text_box = PanelContainer.new()
	_text_box.add_theme_stylebox_override("panel", UiLook.box(Color(0, 0, 0, 0.8), 0, Color.TRANSPARENT, Vector2(16, 12)))
	_text_box.position = Vector2(EDGE, 22 if _wide() else 126)
	_outhouse.add_child(_text_box)
	var v := UiLook.column(6)
	_text_box.add_child(v)
	_text_from = UiLook.words("", 15, true, UiLook.GOLD)
	_text_from.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_text_from)
	_text_body = UiLook.wrapped("", 17, 236)
	_text_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(_text_body)
	_text_bar = UiLook.bar(236)
	v.add_child(_text_bar)
	_reply_btns.clear()
	for i in 2:
		var b := UiLook.outlined("", 16)
		b.name = "Reply%d" % (i + 1)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: reply_pressed.emit(i))
		v.add_child(b)
		_reply_btns.append(b)

func update_telemetry(s: Dictionary) -> void:
	_state = s
	_phase = str(s.get("phase", ""))
	_play.visible = _phase in ["outhouse", "flying"] and (_page == null or _paused_page)
	if not _play.visible:
		return
	_flight.visible = _phase == "flying"
	_outhouse.visible = _phase == "outhouse"
	var rush: bool = s.get("rush", false)
	_set_bar("dignity", s.get("dignity", 100.0), not rush)
	_set_bar("suspicion", s.get("suspicion", 0.0), not rush and float(s.get("suspicion", 0.0)) > 0.5)
	_set_bar("relief", s.get("relief", 0.0), _phase == "outhouse")
	_set_bar("battery", s.get("battery", 100.0), _phase == "flying" and float(s.get("battery", 100.0)) <= 50.0)
	if _phase == "flying":
		var goal := UiLook.star_code(str(s.get("goal", "")))
		if _goal.text != goal: _goal.text = goal
		_tip.text = str(s.get("tip", ""))
		_tip.visible = not _tip.text.is_empty()
		var challenge_summary := str(s.get("challenge_summary", ""))
		var compact_portrait := not _wide() and _screen().y > 0.0 and _screen().y < 520.0
		_challenge_label.text = challenge_summary
		_challenge_label.max_lines_visible = 1 if compact_portrait else -1
		_challenge_label.visible = not challenge_summary.is_empty()
		_tip_box.visible = _tip.visible or _challenge_label.visible
		if not _wide() and _flight_low != null:
			if compact_portrait:
				_tip.custom_minimum_size.x = 100.0
				_challenge_label.custom_minimum_size.x = 100.0
				_tip_box.position = Vector2(8.0, 8.0)
				_tip_box.size = Vector2.ZERO
				_rush_label.add_theme_font_size_override("font_size", 22)
				_rush_label.offset_top = 56.0
				_goal.add_theme_font_size_override("normal_font_size", 17)
				_line.add_theme_font_size_override("font_size", 15)
				_flight_low.add_theme_constant_override("separation", 2)
				_flight_low.offset_top = 92.0
			else:
				_tip.custom_minimum_size.x = 222.0
				_challenge_label.custom_minimum_size.x = 222.0
				_tip_box.position = Vector2(EDGE, 136.0)
				_rush_label.add_theme_font_size_override("font_size", 54)
				_rush_label.offset_top = 58.0
				_goal.add_theme_font_size_override("normal_font_size", 22)
				_line.add_theme_font_size_override("font_size", 18)
				_flight_low.add_theme_constant_override("separation", 8)
				_flight_low.offset_top = 264.0 if _challenge_label.visible else 212.0
		_colour(_tip, UiLook.ALERT if s.get("alert", false) else UiLook.WHITE)
		_rush_label.visible = rush
		if rush: _rush_label.text = StoryChapters.clock(ceilf(float(s.get("rush_time", 0.0))))
		_goal_pos = s.get("goal_pos", Vector3.ZERO)
	else:
		_update_outhouse(s)

## Setting a colour lays the words out again even when it is the same one, so only do it for a change.
func _colour(l: Label, c: Color) -> void:
	if l.get_theme_color("font_color") != c: l.add_theme_color_override("font_color", c)

func _set_bar(id: String, value: float, shown: bool) -> void:
	_bars[id][0].visible = shown
	_bars[id][1].value = value

func _update_outhouse(s: Dictionary) -> void:
	var waiting: bool = s.get("waiting", false)
	var knock: bool = s.get("knock", false)
	var text: bool = s.get("text", false)
	_knock_box.visible = knock
	_text_box.visible = text
	_why.visible = waiting
	_launch_btn.visible = waiting
	for c: Control in [_strain, _strain_mark, _action_row]:
		c.visible = not waiting and not knock
	if _action_row.visible == false and _push_btn.button_pressed:
		push_changed.emit(false)
	_brace_btn.disabled = not bool(s.get("brace_ready", true))
	var cause := str(s.get("cause", ""))
	_cause_label.text = cause
	_cause_box.visible = not text and not cause.is_empty()
	var strain := float(s.get("strain", 0.0))
	_strain.value = strain
	_strain_mark.text = "Let go!" if strain > 80.0 else ("Steady. Right there." if strain >= 35.0 and s.get("pushing", false) else "Hold to push. Stay on the gold.")
	_colour(_strain_mark, UiLook.ALERT if strain > 80.0 else UiLook.WHITE)
	_why.text = str(s.get("why", ""))
	if knock:
		_knock_text.text = str(s.get("knock_quote", ""))
		_knock_bar.value = float(s.get("knock_left", 1.0)) * 100.0
	if text:
		_text_from.text = str(s.get("text_from", ""))
		_text_body.text = str(s.get("text_body", ""))
		_text_bar.value = float(s.get("text_left", 1.0)) * 100.0
		var replies: Array = s.get("replies", [])
		for i in mini(2, replies.size()):
			_reply_btns[i].text = str(replies[i]["say"]) if touch else "%d   %s" % [i + 1, replies[i]["say"]]
		_text_box.reset_size()

## One spoken or written line above the goal. The next one replaces it.
func show_line(text: String, is_alert := false) -> void:
	if _line == null: return
	_line.text = text
	_line.add_theme_color_override("font_color", UiLook.ALERT if is_alert else UiLook.WHITE)
	_line_left = LINE_SECONDS

func _process(delta: float) -> void:
	if get_tree().paused: return
	_line_left = maxf(0.0, _line_left - delta)
	_line.modulate.a = clampf(_line_left * 2.0, 0.0, 1.0)
	# In the outhouse the same place holds the push bar, the knock or the reason to launch.
	_line.visible = _line_left > 0.0 and (_phase == "flying")
	if _phase == "outhouse" and _line_left > 0.0 and not _state.get("knock", false) and not _state.get("waiting", false):
		_strain_mark.text = _line.text
	_place_arrow()

## A small arrow at the edge of the picture, only while the goal is outside it.
func _place_arrow() -> void:
	_arrow.visible = false
	var cam := get_viewport().get_camera_3d()
	if _phase != "flying" or cam == null: return
	var size := _screen()
	var behind := cam.is_position_behind(_goal_pos)
	var at := cam.unproject_position(_goal_pos)
	if not behind and Rect2(Vector2.ZERO, size).grow(-12).has_point(at): return
	var local := cam.global_transform.affine_inverse() * _goal_pos
	var dir := Vector2(local.x, -local.y)
	if behind: dir = Vector2(signf(local.x) if absf(local.x) > 0.01 else 1.0, 0.15)
	dir = dir.normalized()
	var half := size * 0.5 - Vector2(26, 26)
	var k := minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	_arrow.position = size * 0.5 + dir * k
	_arrow.rotation = dir.angle()
	_arrow.visible = true

# ---- pages ----------------------------------------------------------------------------------------------------

func _open(page: String, again: Callable) -> void:
	if _page != null:
		_page.name = "Old"
		_page.queue_free()
	page_name = page
	_page_again = again
	_page_opened_ms = Time.get_ticks_msec()
	_page = _full(_view)
	_page.name = "Page"
	_page.mouse_filter = Control.MOUSE_FILTER_STOP
	_paused_page = false
	_play.visible = false

func close_page() -> void:
	if _page != null: _page.queue_free()
	_page = null
	page_name = ""
	_page_again = Callable()
	_paused_page = false

func _on(b: Button, act: Callable) -> Button:
	b.pressed.connect(func() -> void:
		if Time.get_ticks_msec() - _page_opened_ms >= PAGE_GUARD_MS: act.call())
	return b

func _focus(b: Button) -> void:
	if not touch: b.grab_focus.call_deferred()

## The dark band across a dimmed picture that carries every page but the title.
func _band(dim := true) -> VBoxContainer:
	if dim:
		var shade := ColorRect.new()
		shade.color = UiLook.DIM
		shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_page.add_child(shade)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", UiLook.box(UiLook.DARK, 0, Color.TRANSPARENT, Vector2(EDGE, 16)))
	band.anchor_right = 1.0
	band.anchor_top = 0.5
	band.anchor_bottom = 0.5
	band.grow_vertical = Control.GROW_DIRECTION_BOTH
	_page.add_child(band)
	var v := UiLook.column(10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	band.add_child(v)
	return v

func _air(v: VBoxContainer, tall := 6.0) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = tall
	v.add_child(gap)

func _measure() -> float:
	return minf(620, _screen().x - 2 * EDGE)

func _heading(text: String, colour := UiLook.GOLD) -> Label:
	var size := 84.0
	var width := UiLook.title_font().get_string_size(text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size * UiLook.TITLE_SCALE)).x
	var room := _screen().x - 2 * EDGE
	return UiLook.title(text, size * minf(1.0, room / width), colour)

func _centred(l: Label) -> Label:
	l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return l

func show_title(done: int) -> void:
	_open("title", show_title.bind(done))
	var shade := TextureRect.new()
	var g := Gradient.new()
	var green := Color("0b1508")
	if _wide():
		g.offsets = PackedFloat32Array([0.40, 0.56, 0.72, 1.0])
		g.colors = PackedColorArray([Color(green, 0), Color(green, 0.38), Color(green, 0.72), Color(green, 0.85)])
	else:
		g.offsets = PackedFloat32Array([0.42, 0.62, 1.0])
		g.colors = PackedColorArray([Color(green, 0), Color(green, 0.7), Color(green, 0.88)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256 if _wide() else 4
	t.height = 4 if _wide() else 256
	if not _wide(): t.fill_to = Vector2(0, 1)
	shade.texture = t
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(shade)

	var v := UiLook.column(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER if _wide() else BoxContainer.ALIGNMENT_END
	v.anchor_bottom = 1.0
	if not _wide(): v.offset_bottom = -44
	v.anchor_left = 1.0 if _wide() else 0.5
	v.anchor_right = v.anchor_left
	v.offset_left = -356.0 if _wide() else -150.0
	v.offset_right = v.offset_left + 300.0
	_page.add_child(v)
	var name_ := UiLook.title("Captain's\nLog", 86 if _wide() else 92, UiLook.WHITE)
	name_.add_theme_constant_override("line_spacing", -20)
	v.add_child(name_)
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	v.add_child(gap)
	var next := mini(done, StoryChapters.count() - 1)
	var all_done := done >= StoryChapters.count()
	var go := UiLook.row("Play" if done == 0 else ("Play again" if all_done else "Continue"), 25, true, UiLook.GOLD)
	go.name = "Go"
	_start_btn = go
	if all_done: next = 0
	v.add_child(_on(go, func() -> void: chapter_chosen.emit(next)))
	var sub := UiLook.words(StoryChapters.label(next), 16)
	sub.modulate.a = 0.85
	v.add_child(sub)
	_air(v, 8)
	var challenge_row := HBoxContainer.new()
	challenge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	challenge_row.add_theme_constant_override("separation", 12)
	var daily_btn := UiLook.row("Daily challenge", 18)
	daily_btn.name = "DailyButton"
	var endless_btn := UiLook.row("Endless", 18)
	endless_btn.name = "EndlessButton"
	challenge_row.add_child(_on(daily_btn, func() -> void: daily_chosen.emit()))
	challenge_row.add_child(_on(endless_btn, func() -> void: endless_chosen.emit()))
	v.add_child(challenge_row)
	v.add_child(_on(UiLook.row("90-second rush", 20), func() -> void: rush_chosen.emit()))
	var util_row := HBoxContainer.new()
	util_row.alignment = BoxContainer.ALIGNMENT_CENTER
	util_row.add_theme_constant_override("separation", 16)
	util_row.add_child(_on(UiLook.row("Chapters", 18), show_chapters.bind(done)))
	util_row.add_child(_on(UiLook.row("Settings", 18), show_settings.bind(show_title.bind(done))))
	v.add_child(util_row)
	_focus(go)

func show_chapters(done: int) -> void:
	_open("chapters", show_chapters.bind(done))
	var v := _band()
	var scr := _screen()
	var compact := scr.y < 520.0
	v.add_theme_constant_override("separation", 4 if compact else 0)
	v.add_child(UiLook.title("Chapters", 36 if compact else 54))
	var avail_w := maxf(200.0, scr.x - 2.0 * EDGE)
	var row_font := 17 if compact else 20
	var buttons: Array[Button] = []
	var max_row_w := 0.0
	for i in StoryChapters.count():
		var open := i <= done
		var grade := str(upgrades.grades.get(i, "")) if upgrades != null else ""
		var label_txt := StoryChapters.label(i) + ("" if grade.is_empty() else "   Grade %s" % grade)
		var b := UiLook.row(label_txt, row_font, i == done)
		b.disabled = not open
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var fnt := b.get_theme_font("font")
		var txt_w := (fnt.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, row_font).x if fnt != null else float(label_txt.length()) * float(row_font) * 0.6) + 32.0
		max_row_w = maxf(max_row_w, maxf(b.get_combined_minimum_size().x, txt_w))
		buttons.append(b)
	var use_grid := _wide() and StoryChapters.count() > 5 and (2.0 * max_row_w + 18.0 <= avail_w)
	var col_w := minf(maxf(260.0, max_row_w), floorf((avail_w - 18.0) * 0.5)) if use_grid else minf(maxf(260.0, max_row_w), avail_w)
	var host: Control = v
	var sc: ScrollContainer = null
	if use_grid:
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 18)
		grid.add_theme_constant_override("v_separation", 0)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(grid)
		host = grid
	elif float(StoryChapters.count()) * 48.0 + 160.0 > scr.y:
		sc = ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.follow_focus = true
		sc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		sc.custom_minimum_size = Vector2(minf(maxf(col_w, max_row_w), avail_w), clampf(scr.y - 160.0, 120.0, 360.0))
		var list_box := UiLook.column(0)
		list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(list_box)
		v.add_child(sc)
		host = list_box
	var focused_btn: Button = null
	for i in StoryChapters.count():
		var b := buttons[i]
		b.custom_minimum_size.x = maxf(col_w, minf(max_row_w, avail_w)) if not use_grid else maxf(col_w, max_row_w)
		host.add_child(_on(b, func() -> void: chapter_chosen.emit(i)))
		if i == mini(done, StoryChapters.count() - 1):
			focused_btn = b
			_focus(b)
	if sc != null and focused_btn != null:
		sc.ensure_control_visible.call_deferred(focused_btn)
	_air(v, 2.0 if compact else 6.0)
	var back := UiLook.gold("Back", 18)
	v.add_child(_on(back, show_title.bind(done)))

func show_log_page(i: int, extra: String) -> void:
	_open("log", show_log_page.bind(i, extra))
	var ch := StoryChapters.at(i)
	var v := _band()
	v.add_child(UiLook.words("Chapter %d of %d" % [i + 1, StoryChapters.count()], 16))
	v.add_child(_heading(ch["title"]))
	v.add_child(_centred(UiLook.wrapped("%s. %s" % [ch["time"], ch["opening"]], 20, _measure())))
	if not extra.is_empty():
		v.add_child(_centred(UiLook.wrapped(extra, 18, _measure(), false, Color(1, 1, 1, 0.75))))
	_air(v)
	var b := UiLook.gold("Start")
	v.add_child(_on(b, func() -> void: log_closed.emit()))
	_focus(b)

## info: line, seconds, seen, grade, next (a chapter's name, or empty after the last), optional achievements
func show_chapter_end(info: Dictionary) -> void:
	_open("end", show_chapter_end.bind(info))
	var v := _band()
	var scr := _screen()
	var compact := scr.y < 360.0
	var host: VBoxContainer = v
	var sc: ScrollContainer = null
	if compact:
		v.add_theme_constant_override("separation", 4)
		sc = ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.focus_mode = Control.FOCUS_ALL
		sc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var max_w := maxf(240.0, scr.x - 2.0 * EDGE)
		sc.custom_minimum_size = Vector2(max_w, maxf(64.0, scr.y - 96.0))
		var inner := UiLook.column(4)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(inner)
		v.add_child(sc)
		host = inner
	host.add_child(UiLook.title("Dignity saved", 28) if compact else _heading("Dignity saved"))
	var wrap_w := minf(_measure(), maxf(220.0, scr.x - 2.0 * EDGE - (16.0 if compact else 0.0)))
	host.add_child(_centred(UiLook.wrapped("“%s”" % info["line"], 15 if compact else 21, wrap_w)))
	host.add_child(_facts(info, true))
	var achs: Array = info.get("achievements", [])
	if not achs.is_empty():
		var names := PackedStringArray()
		for a in achs:
			names.append(str(a))
		host.add_child(_centred(UiLook.wrapped("Unlocked: %s" % ", ".join(names), 14 if compact else 16, wrap_w, true, UiLook.GOLD)))
	var last: bool = str(info["next"]).is_empty()
	_air(v, 2.0 if compact else 6.0)
	var b := UiLook.gold("The end" if last else "Next: %s" % info["next"], 18 if compact else 22)
	v.add_child(_on(b, func() -> void: next_chosen.emit()))
	if sc != null:
		var scroll_keys := func(ev: InputEvent) -> void:
			if not (ev is InputEventKey and ev.pressed):
				return
			match (ev as InputEventKey).keycode:
				KEY_UP: sc.scroll_vertical = maxi(0, sc.scroll_vertical - 28)
				KEY_DOWN: sc.scroll_vertical += 28
				KEY_PAGEUP: sc.scroll_vertical = maxi(0, sc.scroll_vertical - int(sc.size.y))
				KEY_PAGEDOWN: sc.scroll_vertical += int(sc.size.y)
				KEY_HOME: sc.scroll_vertical = 0
				KEY_END: sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)
		sc.gui_input.connect(scroll_keys)
		b.gui_input.connect(scroll_keys)
	_focus(b)

## info: line, seconds, seen
func show_caught(info: Dictionary) -> void:
	_open("caught", show_caught.bind(info))
	var v := _band()
	v.add_child(_heading("Caught", UiLook.ALERT))
	v.add_child(_centred(UiLook.wrapped("“%s”" % info["line"], 21, _measure())))
	v.add_child(_facts(info, false))
	_air(v)
	var b := UiLook.gold("Try again", 22)
	v.add_child(_on(b, func() -> void: retry_chosen.emit()))
	v.add_child(_on(UiLook.row("Leave", 18), func() -> void: title_chosen.emit()))
	_focus(b)

func _facts(info: Dictionary, graded: bool) -> Label:
	var t := "Time %s   ·   %s" % [StoryChapters.clock(info["seconds"]), StoryChapters.seen_words(info["seen"])]
	if graded: t += "   ·   Grade %s" % info["grade"]
	return _centred(UiLook.wrapped(t, 17, _measure()))

func show_rush_end(info: Dictionary) -> void:
	_open("rush_end", show_rush_end.bind(info))
	var v := _band()
	var mode := str(info.get("mode", "rush"))
	var daily_cleared := bool(info.get("cleared", int(info.get("deliveries", 0)) >= DailyChallengeDirector.DAILY_CLEAR_DELIVERIES))
	var heading_text := ("Daily cleared" if daily_cleared else "Daily over") if mode == "daily" else ("Endless over" if mode == "endless" else "Time's up")
	v.add_child(_heading(heading_text))
	v.add_child(UiLook.words("New best!" if info["is_new_best"] else "Best so far: %d" % info["best_score"], 21, true))
	v.add_child(_centred(UiLook.wrapped("%d points   ·   %d deliveries   ·   %d through the moon" % [info["score"], info["deliveries"], info["bullseyes"]], 18, _measure())))
	if mode == "daily":
		var d_streak := int(info.get("daily_streak", 0))
		var mods: Array = info.get("modifiers", [])
		var mod_line := "Daily streak: %d %s" % [d_streak, "day" if d_streak == 1 else "days"]
		if not mods.is_empty():
			var mod_names := PackedStringArray()
			for m in mods:
				mod_names.append(str(m))
			mod_line += "   ·   " + " · ".join(mod_names)
		v.add_child(_centred(UiLook.wrapped(mod_line, 16, _measure(), true, UiLook.GOLD)))
	elif mode == "endless":
		v.add_child(_centred(UiLook.wrapped("Wave %d   ·   Best streak ×%d" % [int(info.get("endless_wave", 1)), int(info.get("endless_best_streak", 1))], 16, _measure(), true, UiLook.GOLD)))
	_air(v)
	var b := UiLook.gold("Again", 22)
	b.name = "AgainButton"
	v.add_child(_on(b, func() -> void: retry_chosen.emit()))
	v.add_child(_on(UiLook.row("Leave", 18), func() -> void: title_chosen.emit()))
	_focus(b)

func show_upgrades(unlocked: Dictionary) -> void:
	_open("upgrades", show_upgrades.bind(unlocked))
	var v := _band()
	v.add_child(UiLook.title("Pick one for the drone", 54 if _wide() else 38))
	var grid := GridContainer.new()
	grid.columns = 2 if _wide() else 1
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(grid)
	var first: Button
	for i in UpgradeManager.CATALOG.size():
		var item: Dictionary = UpgradeManager.CATALOG[i]
		var owned := bool(unlocked.get(item["id"], false))
		var b := UiLook.outlined("", 18)
		b.custom_minimum_size = Vector2(290, 74)
		b.disabled = owned
		var c := UiLook.column(0)
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		c.add_child(UiLook.words(item["name"], 20, true, UiLook.WHITE if owned else UiLook.GOLD))
		c.add_child(UiLook.words("Fitted" if owned else item["desc"], 15))
		c.modulate.a = 0.5 if owned else 1.0
		b.add_child(c)
		grid.add_child(_on(b, func() -> void: upgrade_chosen.emit(i)))
		if first == null and not owned: first = b
	if first != null: _focus(first)

func show_pause() -> void:
	if _page != null: return
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	push_changed.emit(false)
	_pause_page()

func _pause_page() -> void:
	_open("pause", _pause_page)
	_paused_page = true
	var v := _band()
	v.add_theme_constant_override("separation", 0)
	v.add_child(UiLook.title("Paused", 54))
	_air(v)
	var b := UiLook.gold("Resume")
	v.add_child(_on(b, resume))
	if _phase == "flying":
		v.add_child(_on(UiLook.row("Send the drone home", 19), func() -> void: resume(); home_pressed.emit()))
		v.add_child(_on(UiLook.row("Change the camera", 19), func() -> void: resume(); camera_pressed.emit()))
	v.add_child(_on(UiLook.row("Start over", 19), func() -> void: _unpause(); retry_chosen.emit()))
	v.add_child(_on(UiLook.row("Settings", 19), show_settings.bind(_pause_page)))
	v.add_child(_on(UiLook.row("Leave", 19), func() -> void: _unpause(); title_chosen.emit()))
	if not touch:
		v.add_child(_centred(UiLook.wrapped("Fly: W A S D and the mouse.  Up: Space.  Down: C.  Faster: Shift.  Drop: F or click.  Camera: V.", 15, _measure(), false, Color(1, 1, 1, 0.7))))
	_focus(b)

func _unpause() -> void:
	close_page()
	get_tree().paused = false

func resume() -> void:
	_unpause()
	if not _state.is_empty(): update_telemetry(_state)
	if _phase == "flying" and not touch: flight_resumed.emit()

func show_settings(back_to: Callable) -> void:
	_open("settings", show_settings.bind(back_to))
	var v := _band()
	v.add_child(UiLook.title("Settings", 54))
	for s in [["Look speed", "mouse_sens_mult", 0.3, 2.2], ["Field of view", "base_fov", 70.0, 105.0], ["Sound", "master_vol", 0.0, 1.0]]:
		var h := HBoxContainer.new()
		h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		h.add_theme_constant_override("separation", 16)
		var l := UiLook.words(s[0], 19)
		l.custom_minimum_size.x = 130
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		h.add_child(l)
		h.add_child(_slider(s[1], s[2], s[3]))
		v.add_child(h)
	_air(v)
	var b := UiLook.gold("Done")
	v.add_child(_on(b, func() -> void:
		if upgrades != null: upgrades.save_stats()
		back_to.call()))
	_focus(b)

func _slider(setting: String, low: float, high: float) -> HSlider:
	var s := HSlider.new()
	s.name = setting
	s.min_value = low
	s.max_value = high
	s.step = (high - low) / 100.0
	s.custom_minimum_size = Vector2(190, 44)
	var track := UiLook.box(Color(1, 1, 1, 0.33))
	track.content_margin_top = 5
	var fill := UiLook.box(UiLook.GOLD)
	fill.content_margin_top = 5
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	for icon in ["grabber", "grabber_highlight"]: s.add_theme_icon_override(icon, _knob())
	if upgrades != null: s.value = upgrades.get(setting)
	if setting == "master_vol" and AudioServer.is_bus_mute(0): s.value = 0.0
	s.value_changed.connect(func(x: float) -> void:
		if setting == "master_vol": sound_moved.emit()
		if upgrades != null: upgrades.set(setting, x)
		settings_changed.emit())
	return s

static func _knob() -> Texture2D:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48: for x in 48:
		var a := clampf(23.0 - Vector2(x - 23.5, y - 23.5).length(), 0.0, 1.0)
		img.set_pixel(x, y, Color(1, 1, 1, a))
	var t := ImageTexture.create_from_image(img)
	t.set_size_override(Vector2i(24, 24))
	return t

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	if event.keycode == KEY_ESCAPE or event.keycode == KEY_P:
		if page_name == "pause": resume()
		elif _page == null and _phase in ["outhouse", "flying"]: show_pause()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_B and _page == null and _phase == "outhouse":
		brace_pressed.emit()
		get_viewport().set_input_as_handled()
