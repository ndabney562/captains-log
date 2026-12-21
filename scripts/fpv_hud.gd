extends CanvasLayer
class_name FPVHud

## v0.7.0 Complete Stylized Game HUD & Dual-Phase UI
## - Custom stylized amber/emerald/slate buttons (zero default grey Godot chrome)
## - Pre-Session Meal Selector (Trail Mix / Gas Station Sushi / Three-Alarm Chili)
## - Inside-the-Outhouse Throne Room UI (Relief bar, Strain Sweet-Spot meter, Hold-to-Push / Launch Drone)
## - Clean Drone Rescue HUD (custom visual battery bar, sleek objective pill, edge-clamped 3D waypoint)
## - Maritime-style Captain's Log Entry debrief card at 100% Relief

@onready var top_bar: PanelContainer = $TopBar
@onready var telemetry_lbl: Label = $TopBar/TelemetryLabel
@onready var objective_lbl: Label = $ObjectiveLabel
@onready var intercom_panel: PanelContainer = $IntercomPanel
@onready var intercom_title: Label = $IntercomPanel/VBox/HeaderLabel
@onready var intercom_item: Label = $IntercomPanel/VBox/ItemLabel
@onready var intercom_quote: Label = $IntercomPanel/VBox/QuoteLabel
@onready var panic_bar: ProgressBar = $IntercomPanel/VBox/PanicBar
@onready var bottom_bar: PanelContainer = $BottomBar
@onready var cargo_lbl: Label = $BottomBar/CargoLabel
@onready var toast_lbl: Label = $ToastLabel

var _toast_timer: float = 0.0
var _osd_canvas: Control
var _pitch: float = 0.0
var _roll: float = 0.0
var _wp_pos: Vector2 = Vector2.ZERO
var _wp_visible: bool = false
var _wp_offscreen: bool = false
var _wp_label: String = ""
var _wp_is_pickup: bool = true

var _in_throne: bool = false
var _throne_relief: float = 0.0
var _throne_strain: float = 0.0
var _throne_composure: float = 100.0
var _throne_waiting: bool = false
var _throne_next_ms: float = 35.0
var _throne_meal: String = ""
var _inlaw_susp: float = 0.0
var _batt_pct: float = 100.0
var _score_cur: int = 0
var _streak_cur: int = 1
var _rush_on: bool = false
var _rush_time: float = 90.0

var _is_perched: bool = false
var _is_target_locked: bool = false
var _is_fpv_cam: bool = false
var _is_mobile: bool = false
var _panic_fill: StyleBoxFlat

var _upgrade_panel: PanelContainer
var _upgrade_body: Label
var _stunt_panel: PanelContainer
var _stunt_title: Label
var _stunt_pts: Label
var _stunt_timer: float = 0.0

# Throne Room Interactive Panel
var _throne_ui: Control
var _throne_btn: Button
var _throne_crisis_lbl: Label
var _knock_btn: Button
var _text_btn: Button

# Menu & Meal Selector
var _menu_overlay: ColorRect
var _menu_title: Label
var _menu_sub: Label
var _menu_stats: Label
var _meal_row: HBoxContainer
var _meal_btns: Array[Button] = []
var _selected_meal: int = 1
var _start_btn: Button
var _rush_btn: Button
var _sens_slider: HSlider
var _sens_val: Label
var _fov_slider: HSlider
var _fov_val: Label
var _vol_slider: HSlider
var _vol_val: Label
var _is_title_mode: bool = true
var _menu_open: bool = false

const GAME_VERSION: String = "v0.9.0"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_is_mobile = OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("web_ios") or OS.has_feature("web_android")
	_apply_studio_theme()
	# Hide legacy raw TopBar (we draw a crisp custom vector score + battery bar instead)
	if top_bar != null:
		top_bar.visible = false
	if _is_mobile and bottom_bar != null:
		bottom_bar.visible = false

	_osd_canvas = Control.new()
	_osd_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_osd_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_osd_canvas.draw.connect(_draw_osd_overlay)
	add_child(_osd_canvas)

	_build_throne_room_ui()
	_build_upgrade_panel()
	_build_stunt_popup()
	_build_menu_overlay()
	call_deferred("_show_title_screen")

func _make_glass(border_col: Color, radius: int = 12, bg_alpha: float = 0.80) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.12, bg_alpha)
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	sb.shadow_size = 6
	return sb

func _style_button(btn: Button, bg: Color, border: Color, text_col: Color = Color(0.98, 0.99, 1.0), radius: int = 12) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	var n := StyleBoxFlat.new()
	n.bg_color = bg; n.border_color = border
	n.set_border_width_all(2); n.set_corner_radius_all(radius)
	n.content_margin_left = 14; n.content_margin_right = 14; n.content_margin_top = 8; n.content_margin_bottom = 8
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.14)
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = bg.darkened(0.12)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)

func _apply_studio_theme() -> void:
	bottom_bar.add_theme_stylebox_override("panel", _make_glass(Color(0.55, 0.85, 1.0, 0.20), 12, 0.68))

	var ic_style := _make_glass(Color(0.96, 0.66, 0.22, 0.50), 12, 0.78)
	ic_style.border_width_left = 4
	intercom_panel.add_theme_stylebox_override("panel", ic_style)
	intercom_panel.offset_top = 72.0
	intercom_panel.offset_bottom = 182.0

	objective_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.74))
	objective_lbl.add_theme_font_size_override("font_size", 15)
	objective_lbl.add_theme_stylebox_override("normal", _make_glass(Color(0.32, 1.0, 0.68, 0.50), 16, 0.82))

	intercom_title.add_theme_color_override("font_color", Color(1.0, 0.76, 0.34))
	intercom_title.add_theme_font_size_override("font_size", 11)
	intercom_item.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	intercom_item.add_theme_font_size_override("font_size", 15)
	intercom_quote.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	intercom_quote.add_theme_font_size_override("font_size", 12)

	cargo_lbl.add_theme_color_override("font_color", Color(0.84, 0.92, 0.98, 0.90))
	cargo_lbl.add_theme_font_size_override("font_size", 12)

	toast_lbl.add_theme_font_size_override("font_size", 14)
	toast_lbl.add_theme_stylebox_override("normal", _make_glass(Color(0.96, 0.76, 0.28, 0.50), 14, 0.84))

	var p_bg := StyleBoxFlat.new()
	p_bg.bg_color = Color(1, 1, 1, 0.14); p_bg.set_corner_radius_all(5)
	_panic_fill = StyleBoxFlat.new()
	_panic_fill.bg_color = Color(0.28, 0.90, 0.58); _panic_fill.set_corner_radius_all(5)
	panic_bar.add_theme_stylebox_override("background", p_bg)
	panic_bar.add_theme_stylebox_override("fill", _panic_fill)

func _build_throne_room_ui() -> void:
	_throne_ui = Control.new()
	_throne_ui.name = "ThroneRoomUI"
	_throne_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_throne_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_throne_ui.visible = false
	add_child(_throne_ui)

	_throne_crisis_lbl = Label.new()
	_throne_crisis_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_throne_crisis_lbl.offset_left = -260.0
	_throne_crisis_lbl.offset_right = 260.0
	_throne_crisis_lbl.offset_top = -172.0
	_throne_crisis_lbl.offset_bottom = -132.0
	_throne_crisis_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_throne_crisis_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_throne_crisis_lbl.add_theme_font_size_override("font_size", 15)
	_throne_crisis_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
	_throne_crisis_lbl.add_theme_stylebox_override("normal", _make_glass(Color(1.0, 0.68, 0.20, 0.55), 14, 0.84))
	_throne_ui.add_child(_throne_crisis_lbl)

	_throne_btn = Button.new()
	_throne_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_throne_btn.offset_left = -165.0
	_throne_btn.offset_right = 165.0
	_throne_btn.offset_top = -114.0
	_throne_btn.offset_bottom = -42.0
	_throne_btn.text = "HOLD TO PUSH  [SPACE]"
	_throne_btn.add_theme_font_size_override("font_size", 18)
	_style_button(_throne_btn, Color(0.14, 0.56, 0.38, 0.95), Color(0.36, 1.0, 0.68, 0.95), Color(1, 1, 1), 18)
	_throne_btn.button_down.connect(func() -> void:
		var md := get_node_or_null("../MissionDirector") as MissionDirector
		if md != null and md.throne != null:
			if md.throne.waiting_for_supply:
				md.launch_drone_from_throne()
			else:
				md.throne.set_pushing(true)
	)
	_throne_btn.button_up.connect(func() -> void:
		var md := get_node_or_null("../MissionDirector") as MissionDirector
		if md != null and md.throne != null:
			md.throne.set_pushing(false)
	)
	_throne_ui.add_child(_throne_btn)

	_knock_btn = Button.new()
	_knock_btn.set_anchors_preset(Control.PRESET_CENTER)
	_knock_btn.offset_left = -210.0; _knock_btn.offset_right = 210.0
	_knock_btn.offset_top = -36.0; _knock_btn.offset_bottom = 36.0
	_knock_btn.visible = false
	_knock_btn.add_theme_font_size_override("font_size", 16)
	_style_button(_knock_btn, Color(0.86, 0.18, 0.16, 0.96), Color(1.0, 0.62, 0.36, 1.0), Color(1, 1, 1), 16)
	_knock_btn.pressed.connect(func() -> void:
		var md := get_node_or_null("../MissionDirector") as MissionDirector
		if md != null and md.throne != null: md.throne.kick_door_shut()
	)
	_throne_ui.add_child(_knock_btn)

	_text_btn = Button.new()
	_text_btn.set_anchors_preset(Control.PRESET_CENTER)
	_text_btn.offset_left = -235.0; _text_btn.offset_right = 235.0
	_text_btn.offset_top = -44.0; _text_btn.offset_bottom = 44.0
	_text_btn.visible = false
	_text_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_text_btn, Color(0.10, 0.36, 0.68, 0.96), Color(0.45, 0.85, 1.0, 1.0), Color(1, 1, 1), 16)
	_text_btn.pressed.connect(func() -> void:
		var md := get_node_or_null("../MissionDirector") as MissionDirector
		if md != null and md.throne != null: md.throne.send_excuse_reply()
	)
	_throne_ui.add_child(_text_btn)

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_lbl.visible = false
	if _stunt_timer > 0.0 and _stunt_panel != null:
		_stunt_timer -= delta
		_stunt_panel.modulate.a = clampf(_stunt_timer * 1.6, 0.0, 1.0)
		if _stunt_timer <= 0.0:
			_stunt_panel.visible = false
	_update_3d_waypoint()
	if _osd_canvas != null:
		_osd_canvas.queue_redraw()

func _update_3d_waypoint() -> void:
	if _in_throne:
		_wp_visible = false
		return
	var cam := get_viewport().get_camera_3d()
	var mission := get_node_or_null("../MissionDirector") as MissionDirector
	var drone := get_node_or_null("../Drone") as DroneController
	if cam == null or mission == null or drone == null:
		_wp_visible = false
		return

	var target_pos: Vector3
	if drone.carried_item != null:
		target_pos = Vector3(0.0, 2.2, -38.5)
		_wp_is_pickup = false
	elif mission.current_req != null:
		target_pos = mission.current_req.global_position + Vector3(0.0, 0.55, 0.0)
		_wp_is_pickup = true
	else:
		_wp_visible = false
		return

	var vp := get_viewport().get_visible_rect().size
	var dist_m: int = int(round(drone.global_position.distance_to(target_pos)))
	var behind: bool = cam.is_position_behind(target_pos)
	var screen_p: Vector2 = cam.unproject_position(target_pos)
	if behind:
		screen_p = Vector2(vp.x - screen_p.x, vp.y * 0.52)
		screen_p.x = 56.0 if screen_p.x < vp.x * 0.5 else (vp.x - 56.0)
	_wp_offscreen = behind or screen_p.x < 48.0 or screen_p.x > vp.x - 48.0 or screen_p.y < 76.0 or screen_p.y > vp.y - 72.0
	_wp_pos = Vector2(clampf(screen_p.x, 56.0, vp.x - 56.0), clampf(screen_p.y, 82.0, vp.y - 78.0))
	var tag: String = ("PICKUP %dm" % dist_m) if _wp_is_pickup else ("DROP %dm" % dist_m)
	if _wp_offscreen:
		tag = ("◀ " + tag) if _wp_pos.x < vp.x * 0.5 else (tag + " ▶")
	_wp_label = tag
	_wp_visible = true

func _draw_pill(rect: Rect2, bg: Color, border: Color) -> void:
	_osd_canvas.draw_rect(rect, bg, true)
	_osd_canvas.draw_rect(rect, border, false, 1.5)

func _draw_osd_overlay() -> void:
	if _menu_open:
		return
	var vp := get_viewport().get_visible_rect().size
	var center := vp * 0.5
	var font := ThemeDB.fallback_font

	# 1. Top-Left Custom Stylized Score & Visual Battery Badge
	var pill_w: float = 256.0
	_draw_pill(Rect2(14.0, 14.0, pill_w, 46.0), Color(0.05, 0.07, 0.12, 0.82), Color(0.96, 0.68, 0.22, 0.55))
	if _rush_on:
		var t_col: Color = Color(1.0, 0.36, 0.36) if _rush_time < 15.0 else Color(1.0, 0.86, 0.36)
		_osd_canvas.draw_string(font, Vector2(26.0, 34.0), "RUSH %.1fs" % _rush_time, HORIZONTAL_ALIGNMENT_LEFT, 120, 15, t_col)
		_osd_canvas.draw_string(font, Vector2(146.0, 34.0), "%d PTS" % _score_cur, HORIZONTAL_ALIGNMENT_RIGHT, 110, 14, Color(0.95, 0.98, 1.0))
	else:
		_osd_canvas.draw_string(font, Vector2(26.0, 34.0), "%d PTS" % _score_cur, HORIZONTAL_ALIGNMENT_LEFT, 130, 16, Color(1.0, 0.86, 0.36))
		_osd_canvas.draw_string(font, Vector2(158.0, 34.0), "×%d STREAK" % _streak_cur, HORIZONTAL_ALIGNMENT_RIGHT, 98, 13, Color(0.42, 1.0, 0.74))

	# Visual Battery / Dignity Bar inside the top-left badge
	var bar_x: float = 26.0; var bar_y: float = 44.0; var bar_w: float = pill_w - 24.0; var bar_h: float = 7.0
	_osd_canvas.draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(1, 1, 1, 0.14), true)
	var pct_v: float = (_throne_composure if _in_throne else _batt_pct) / 100.0
	var fill_c: Color = Color(0.28, 0.92, 0.60) if pct_v > 0.45 else (Color(1.0, 0.72, 0.20) if pct_v > 0.22 else Color(0.98, 0.30, 0.26))
	_osd_canvas.draw_rect(Rect2(bar_x, bar_y, bar_w * clampf(pct_v, 0.0, 1.0), bar_h), fill_c, true)

	# 2. Throne Room Custom Vector Gauges (Relief Progress + Strain Sweet-Spot Meter)
	if _in_throne:
		var gw: float = minf(420.0, vp.x - 64.0)
		var gx: float = center.x - gw * 0.5
		var gy: float = 74.0

		# Relief Progress Panel
		_draw_pill(Rect2(gx - 14.0, gy - 10.0, gw + 28.0, 108.0), Color(0.05, 0.07, 0.12, 0.84), Color(0.96, 0.68, 0.22, 0.55))
		_osd_canvas.draw_string(font, Vector2(gx, gy + 10.0), "CAPTAIN'S LOG PROGRESS  (%s)" % _throne_meal.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, int(gw - 60.0), 12, Color(0.86, 0.92, 0.98))
		_osd_canvas.draw_string(font, Vector2(gx + gw - 54.0, gy + 10.0), "%d%%" % int(round(_throne_relief)), HORIZONTAL_ALIGNMENT_RIGHT, 54, 14, Color(0.42, 1.0, 0.74))

		# Relief Bar + Next Crisis Notch
		_osd_canvas.draw_rect(Rect2(gx, gy + 18.0, gw, 16.0), Color(1, 1, 1, 0.12), true)
		_osd_canvas.draw_rect(Rect2(gx, gy + 18.0, gw * clampf(_throne_relief / 100.0, 0.0, 1.0), 16.0), Color(0.28, 0.92, 0.60), true)
		if _throne_next_ms < 100.0:
			var nx: float = gx + gw * (_throne_next_ms / 100.0)
			_osd_canvas.draw_line(Vector2(nx, gy + 15.0), Vector2(nx, gy + 37.0), Color(1.0, 0.78, 0.22), 2.5)

		# Strain Gauge with Sweet-Spot Highlight (35%..78%) and Red Zone (82%..100%)
		var sy: float = gy + 56.0
		_osd_canvas.draw_string(font, Vector2(gx, sy - 4.0), "STRAIN  (Keep in GREEN Sweet Spot · Release to Breathe)", HORIZONTAL_ALIGNMENT_LEFT, int(gw), 11, Color(0.84, 0.90, 0.96))
		_osd_canvas.draw_rect(Rect2(gx, sy + 4.0, gw, 16.0), Color(1, 1, 1, 0.12), true)
		# Sweet-spot band
		_osd_canvas.draw_rect(Rect2(gx + gw * 0.35, sy + 4.0, gw * 0.43, 16.0), Color(0.25, 0.92, 0.56, 0.28), true)
		# Redline zone
		_osd_canvas.draw_rect(Rect2(gx + gw * 0.82, sy + 4.0, gw * 0.18, 16.0), Color(0.98, 0.26, 0.24, 0.32), true)
		var scol: Color = Color(0.98, 0.28, 0.24) if _throne_strain > 80.0 else (Color(0.32, 1.0, 0.66) if _throne_strain >= 35.0 else Color(0.42, 0.82, 1.0))
		_osd_canvas.draw_rect(Rect2(gx, sy + 6.0, gw * clampf(_throne_strain / 100.0, 0.0, 1.0), 12.0), scol, true)
		return

	# 3. Drone Flight Minimal Reticle (FPV only) + Edge-Clamped Waypoint Diamond
	if _is_fpv_cam:
		var col := Color(0.45, 0.98, 0.78, 0.45)
		var pitch_px := _pitch * 65.0
		var cos_r := cos(-_roll * 0.5); var sin_r := sin(-_roll * 0.5)
		var rot := func(v: Vector2) -> Vector2:
			return center + Vector2(v.x * cos_r - v.y * sin_r, v.x * sin_r + v.y * cos_r)
		_osd_canvas.draw_line(rot.call(Vector2(-48, pitch_px)), rot.call(Vector2(-18, pitch_px)), col, 1.5, true)
		_osd_canvas.draw_line(rot.call(Vector2(18, pitch_px)), rot.call(Vector2(48, pitch_px)), col, 1.5, true)
		_osd_canvas.draw_circle(center, 2.2, Color(1.0, 0.84, 0.30, 0.85))

	if _wp_visible:
		var wc: Color = Color(0.32, 1.0, 0.68, 0.95) if _wp_is_pickup else (Color(1.0, 0.88, 0.24, 1.0) if _is_target_locked else Color(1.0, 0.76, 0.28, 0.95))
		var r: float = 10.0 if _is_target_locked else 8.0
		var pts := PackedVector2Array([
			_wp_pos + Vector2(0, -r), _wp_pos + Vector2(r, 0),
			_wp_pos + Vector2(0, r), _wp_pos + Vector2(-r, 0), _wp_pos + Vector2(0, -r)
		])
		_osd_canvas.draw_polyline(pts, wc, 2.2, true)
		_osd_canvas.draw_string(font, _wp_pos + Vector2(-48, 24), _wp_label, HORIZONTAL_ALIGNMENT_CENTER, 96, 12, wc)

func update_telemetry(s: Dictionary) -> void:
	_in_throne = bool(s.get("in_throne", false))
	_throne_relief = float(s.get("throne_relief", 0.0))
	_throne_strain = float(s.get("throne_strain", 0.0))
	_throne_composure = float(s.get("throne_composure", 100.0))
	_throne_waiting = bool(s.get("throne_waiting", false))
	_throne_next_ms = float(s.get("throne_next_ms", 100.0))
	_throne_meal = str(s.get("throne_meal", ""))
	_inlaw_susp = float(s.get("inlaw_suspicion", 0.0))

	_batt_pct = float(s.get("batt", 100.0))
	_score_cur = int(s.get("score", 0))
	_streak_cur = int(s.get("streak", 1))
	_rush_on = bool(s.get("rush_mode", false))
	_rush_time = float(s.get("rush_time", 0.0))

	_pitch = float(s.get("pitch", 0.0))
	_roll = float(s.get("roll", 0.0))
	_is_perched = bool(s.get("perched", false))
	_is_target_locked = bool(s.get("target_locked", false))
	_is_fpv_cam = (str(s.get("cam_mode", "CHASE")) == "FPV")

	if _throne_ui != null:
		_throne_ui.visible = _in_throne and not _menu_open
	intercom_panel.visible = (not _in_throne) and not _menu_open
	if not _is_mobile:
		bottom_bar.visible = (not _in_throne) and not _menu_open

	if _in_throne:
		if _throne_waiting:
			objective_lbl.text = "CRISIS: NEED %s!" % str(s.get("req_name", "")).to_upper()
			objective_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.24))
			_throne_crisis_lbl.text = str(s.get("req_quote", ""))
			_throne_crisis_lbl.visible = true
			_throne_btn.text = "LAUNCH DRONE RESCUE →"
			_style_button(_throne_btn, Color(0.86, 0.54, 0.08, 0.96), Color(1.0, 0.86, 0.34, 1.0), Color(0.06, 0.05, 0.02), 18)
		else:
			objective_lbl.text = "DIGNITY %d%%  ·  IN-LAW SUSPICION %d%%" % [int(round(_throne_composure)), int(round(_inlaw_susp))]
			objective_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36) if _inlaw_susp >= 60.0 else Color(0.45, 1.0, 0.74))
			_throne_crisis_lbl.visible = false
			_throne_btn.text = "HOLD TO PUSH" if _is_mobile else "HOLD TO PUSH  [SPACE]"
			_style_button(_throne_btn, Color(0.12, 0.54, 0.36, 0.94), Color(0.36, 1.0, 0.68, 0.94), Color(1, 1, 1), 18)
		var knock_on: bool = bool(s.get("door_knock_active", false))
		if _knock_btn != null:
			_knock_btn.visible = knock_on and not _throne_waiting
			if knock_on:
				_knock_btn.text = "%s\nTAP TO KICK DOOR SHUT! [K] (%.1fs)" % [str(s.get("door_knock_quote", "")), float(s.get("door_knock_timer", 0.0))]
		var text_on: bool = bool(s.get("text_alert_active", false))
		if _text_btn != null:
			_text_btn.visible = text_on and not _throne_waiting and not knock_on
			if text_on:
				_text_btn.text = "TEXT FROM %s: \"%s\"\nTAP TO REPLY: \"%s\" [T] (%.1fs)" % [str(s.get("text_sender", "")).to_upper(), str(s.get("text_body", "")), str(s.get("text_excuse", "")), float(s.get("text_alert_timer", 0.0))]
		return

	intercom_title.text = "● OUTHOUSE RADIO — REQ #%d" % int(s.get("round", 1))
	intercom_item.text = str(s.get("req_name", ""))
	intercom_quote.text = str(s.get("req_quote", ""))

	var panic_v: float = float(s.get("panic", 8.0))
	panic_bar.value = panic_v
	if _panic_fill != null:
		if panic_v >= 75.0: _panic_fill.bg_color = Color(0.98, 0.28, 0.24)
		elif panic_v >= 45.0: _panic_fill.bg_color = Color(0.98, 0.68, 0.18)
		else: _panic_fill.bg_color = Color(0.28, 0.90, 0.58)

	var carrying := str(s.get("carrying", ""))
	var dp: Vector3 = s.get("drone_pos", Vector3.ZERO)
	var tp: Vector3 = s.get("target_pos", Vector3.ZERO)
	var dist_m: int = int(round(dp.distance_to(tp)))

	if _is_perched:
		objective_lbl.text = "CHARGING (%d%%) — MOVE TO LAUNCH" % int(_batt_pct)
		objective_lbl.add_theme_color_override("font_color", Color(0.35, 1.0, 0.72))
	elif carrying.is_empty():
		objective_lbl.text = "PICK UP: %s (%dm)" % [str(s.get("req_name", "")).to_upper(), dist_m]
		objective_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.74))
		if not _is_mobile:
			cargo_lbl.text = "WASD Fly · Mouse/QE Turn · Space/C Alt · Shift Boost · V Cam (%s) · R Pad · Esc Pause" % str(s.get("cam_mode", "CHASE"))
	elif _is_target_locked:
		objective_lbl.text = "TARGET LOCKED — DROP %s NOW!" % carrying.to_upper()
		objective_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
		if not _is_mobile:
			cargo_lbl.text = "CARRYING: %s (%d%%)  ·  CLICK OR PRESS [F] TO DROP!" % [carrying.to_upper(), int(s.get("integrity", 100))]
	else:
		objective_lbl.text = "DELIVER %s TO OUTHOUSE (%dm)" % [carrying.to_upper(), dist_m]
		objective_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.34))
		if not _is_mobile:
			cargo_lbl.text = "CARRYING: %s (%d%%)  ·  Fly to glowing Outhouse & press [F] or Click to drop" % [carrying.to_upper(), int(s.get("integrity", 100))]

func show_toast(msg: String, is_alert: bool) -> void:
	toast_lbl.text = msg
	toast_lbl.modulate = Color(1.0, 0.48, 0.48) if is_alert else Color(0.52, 1.0, 0.74)
	toast_lbl.visible = true
	_toast_timer = 2.8

func _build_upgrade_panel() -> void:
	_upgrade_panel = PanelContainer.new()
	_upgrade_panel.visible = false
	_upgrade_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_upgrade_panel.position = Vector2(18, 190)
	_upgrade_panel.custom_minimum_size = Vector2(360, 0)
	_upgrade_panel.add_theme_stylebox_override("panel", _make_glass(Color(0.32, 1.0, 0.68, 0.55), 12))
	_upgrade_body = Label.new()
	_upgrade_body.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	_upgrade_body.add_theme_font_size_override("font_size", 12)
	_upgrade_panel.add_child(_upgrade_body)
	add_child(_upgrade_panel)

func refresh_upgrade_panel(upgrades: UpgradeManager, score: int, is_open: bool) -> void:
	if _upgrade_panel == null or upgrades == null: return
	_upgrade_panel.visible = is_open
	if not is_open: return
	var lines: PackedStringArray = ["PORCH UPGRADE BENCH (%d PTS)" % score, "Press [1]–[4] to install · [U] to close", ""]
	for item: Dictionary in UpgradeManager.CATALOG:
		var installed: bool = upgrades.has_upgrade(str(item["id"]))
		var tag: String = "[INSTALLED]" if installed else ("[%s] %d pts" % [str(item["key"]), int(item["cost"])])
		lines.append("%s  %s\n    %s" % [tag, str(item["name"]), str(item["desc"])])
	_upgrade_body.text = "\n".join(lines)

func _build_stunt_popup() -> void:
	_stunt_panel = PanelContainer.new()
	_stunt_panel.visible = false
	_stunt_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stunt_panel.position = Vector2(-180, 102)
	_stunt_panel.custom_minimum_size = Vector2(360, 0)
	_stunt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_stunt_title = Label.new()
	_stunt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stunt_title.add_theme_font_size_override("font_size", 18)
	_stunt_pts = Label.new()
	_stunt_pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stunt_pts.add_theme_font_size_override("font_size", 14)
	_stunt_pts.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	vbox.add_child(_stunt_title); vbox.add_child(_stunt_pts)
	_stunt_panel.add_child(vbox)
	add_child(_stunt_panel)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _menu_open and _is_title_mode and (event.keycode == KEY_ENTER):
			_start_story()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if _menu_open: _resume_game()
			else: _open_pause_menu()
			get_viewport().set_input_as_handled()

func _build_menu_overlay() -> void:
	_menu_overlay = ColorRect.new()
	_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.color = Color(0.03, 0.05, 0.09, 0.68)
	_menu_overlay.visible = false
	add_child(_menu_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(500, 0)
	var cstyle := _make_glass(Color(0.96, 0.68, 0.22, 0.72), 18, 0.92)
	cstyle.content_margin_left = 24; cstyle.content_margin_right = 24
	cstyle.content_margin_top = 18; cstyle.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", cstyle)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_menu_title = Label.new()
	_menu_title.text = "CAPTAIN'S LOG: IN-LAW BBQ"
	_menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_title.add_theme_font_size_override("font_size", 28)
	_menu_title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.30))
	vb.add_child(_menu_title)

	_menu_sub = Label.new()
	_menu_sub.text = "Survive Big Dave's Backyard BBQ from the Outhouse — Protect Your Cover!"
	_menu_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_sub.add_theme_font_size_override("font_size", 13)
	_menu_sub.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
	vb.add_child(_menu_sub)

	# Pre-Session Meal Difficulty Selector
	_meal_row = HBoxContainer.new()
	_meal_row.add_theme_constant_override("separation", 8)
	vb.add_child(_meal_row)
	var meal_labels: Array[String] = ["Dad's Brisket\n1.0× CHILL", "Gas Sushi\n1.5× RISKY", "5-Alarm Chili\n2.2× CHAOS"]
	for mi: int in 3:
		var mb := Button.new()
		mb.text = meal_labels[mi]
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 48)
		mb.add_theme_font_size_override("font_size", 12)
		var idx_copy: int = mi
		mb.pressed.connect(func() -> void:
			_selected_meal = idx_copy
			_refresh_meal_buttons()
		)
		_meal_row.add_child(mb)
		_meal_btns.append(mb)
	_refresh_meal_buttons()

	_menu_stats = Label.new()
	_menu_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_stats.add_theme_font_size_override("font_size", 12)
	_menu_stats.add_theme_color_override("font_color", Color(0.42, 1.0, 0.72))
	vb.add_child(_menu_stats)

	_sens_val = Label.new(); _sens_slider = _add_slider_row(vb, "Look Sensitivity", 0.3, 2.2, 0.05, 1.0, _sens_val)
	_sens_slider.value_changed.connect(_on_settings_changed)
	_fov_val = Label.new(); _fov_slider = _add_slider_row(vb, "Camera FOV", 70.0, 105.0, 1.0, 82.0, _fov_val)
	_fov_slider.value_changed.connect(_on_settings_changed)
	_vol_val = Label.new(); _vol_slider = _add_slider_row(vb, "Master Volume", 0.0, 1.0, 0.05, 0.85, _vol_val)
	_vol_slider.value_changed.connect(_on_settings_changed)

	var launch_row := HBoxContainer.new()
	launch_row.add_theme_constant_override("separation", 10)
	vb.add_child(launch_row)

	_start_btn = Button.new()
	_start_btn.text = "ENTER OUTHOUSE"
	_start_btn.custom_minimum_size = Vector2(0, 46)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.add_theme_font_size_override("font_size", 15)
	_style_button(_start_btn, Color(0.14, 0.58, 0.38, 1.0), Color(0.36, 1.0, 0.68, 1.0), Color(1, 1, 1), 14)
	_start_btn.pressed.connect(func() -> void:
		if _is_title_mode: _start_story()
		else: _resume_game()
	)
	launch_row.add_child(_start_btn)

	_rush_btn = Button.new()
	_rush_btn.text = "90s DRONE RUSH"
	_rush_btn.custom_minimum_size = Vector2(0, 46)
	_rush_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rush_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_rush_btn, Color(0.84, 0.50, 0.08, 1.0), Color(1.0, 0.82, 0.30, 1.0), Color(0.06, 0.05, 0.02), 14)
	_rush_btn.pressed.connect(func() -> void:
		var md := get_node_or_null("../MissionDirector") as MissionDirector
		if md != null: md.start_mode(true)
		_resume_game()
	)
	launch_row.add_child(_rush_btn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)

	var btn_weather := Button.new(); btn_weather.text = "Weather"; btn_weather.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(btn_weather, Color(0.11, 0.16, 0.24, 1.0), Color(0.36, 0.48, 0.64, 0.7), Color(0.92, 0.96, 1.0), 10)
	btn_weather.pressed.connect(func() -> void:
		var md := get_node_or_null("../MissionDirector") as MissionDirector
		if md != null: md._apply_weather((md.weather_idx + 1) % 3)
	)
	row.add_child(btn_weather)

	var btn_cam := Button.new(); btn_cam.text = "Switch Cam"; btn_cam.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(btn_cam, Color(0.11, 0.16, 0.24, 1.0), Color(0.36, 0.48, 0.64, 0.7), Color(0.92, 0.96, 1.0), 10)
	btn_cam.pressed.connect(func() -> void:
		var dr := get_node_or_null("../Drone") as DroneController
		if dr != null: dr.cycle_camera_mode()
	)
	row.add_child(btn_cam)

func _refresh_meal_buttons() -> void:
	for i: int in _meal_btns.size():
		if i == _selected_meal:
			_style_button(_meal_btns[i], Color(0.86, 0.54, 0.10, 0.95), Color(1.0, 0.86, 0.34, 1.0), Color(0.06, 0.05, 0.02), 12)
		else:
			_style_button(_meal_btns[i], Color(0.09, 0.13, 0.20, 0.90), Color(0.32, 0.42, 0.56, 0.65), Color(0.86, 0.92, 0.98), 12)

func _start_story() -> void:
	var md := get_node_or_null("../MissionDirector") as MissionDirector
	if md != null:
		md.start_story_session(_selected_meal)
	_is_title_mode = false
	_menu_open = false
	_menu_overlay.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _add_slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, init_v: float, val_lbl: Label) -> HSlider:
	var hb := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(126, 0)
	lbl.add_theme_font_size_override("font_size", 12)
	hb.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = min_v; sl.max_value = max_v; sl.step = step_v; sl.value = init_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sl)
	val_lbl.custom_minimum_size = Vector2(46, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 12)
	hb.add_child(val_lbl)
	parent.add_child(hb)
	return sl

func _sync_menu_from_save() -> void:
	var md := get_node_or_null("../MissionDirector") as MissionDirector
	if md != null and md.upgrades != null:
		var u: UpgradeManager = md.upgrades
		_menu_stats.text = "BEST SCORE: %d pts  ·  RUSH BEST: %d pts (%d runs)" % [u.best_score, u.best_rush_score, u.best_rush_deliveries]
		_sens_slider.set_value_no_signal(u.mouse_sens_mult)
		_fov_slider.set_value_no_signal(clampf(u.base_fov, 70.0, 105.0))
		_vol_slider.set_value_no_signal(u.master_vol)
	_apply_settings_live()

func _on_settings_changed(_v: float) -> void:
	_apply_settings_live()
	var md := get_node_or_null("../MissionDirector") as MissionDirector
	if md != null and md.upgrades != null:
		md.upgrades.mouse_sens_mult = _sens_slider.value
		md.upgrades.base_fov = _fov_slider.value
		md.upgrades.master_vol = _vol_slider.value
		md.upgrades.save_stats()

func _apply_settings_live() -> void:
	_sens_val.text = "%.2fx" % _sens_slider.value
	_fov_val.text = "%d°" % int(_fov_slider.value)
	_vol_val.text = "%d%%" % int(round(_vol_slider.value * 100.0))
	var dr := get_node_or_null("../Drone") as DroneController
	if dr != null:
		dr.mouse_sensitivity = 0.0020 * _sens_slider.value
		dr.base_fov = _fov_slider.value
	var db: float = linear_to_db(maxf(0.001, _vol_slider.value))
	AudioServer.set_bus_volume_db(0, -80.0 if _vol_slider.value <= 0.01 else db)

func _show_title_screen() -> void:
	_is_title_mode = true
	_menu_open = true
	_menu_title.text = "CAPTAIN'S LOG  %s" % GAME_VERSION
	_menu_sub.text = "Choose Your Pre-Outhouse Meal — Push, Survive Crises & Fly Drone Rescues!"
	_meal_row.visible = true
	_start_btn.text = "ENTER OUTHOUSE"
	_sync_menu_from_save()
	_menu_overlay.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _open_pause_menu() -> void:
	_is_title_mode = false
	_menu_open = true
	_menu_title.text = "PAUSED"
	_meal_row.visible = false
	_start_btn.text = "RESUME"
	_sync_menu_from_save()
	_menu_overlay.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_captain_log_debrief(entry: Dictionary) -> void:
	_is_title_mode = true
	_menu_open = true
	_menu_title.text = "CAPTAIN'S LOG #%d · GRADE %s" % [int(entry.get("log_num", 1)), str(entry.get("grade", "A"))]
	_menu_sub.text = "%s\nTOTAL SCORE: %d PTS (+%d Session Bonus)" % [str(entry.get("summary", "")), int(entry.get("total_score", 0)), int(entry.get("bonus", 0))]
	_meal_row.visible = true
	_start_btn.text = "NEXT SESSION"
	_sync_menu_from_save()
	_menu_overlay.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_rush_debrief(summary: Dictionary) -> void:
	_is_title_mode = true
	_menu_open = true
	var is_rec: bool = bool(summary.get("is_new_best", false))
	_menu_title.text = "NEW RUSH RECORD!" if is_rec else "CAPTAIN'S RUSH COMPLETE"
	_menu_sub.text = "SCORE: %d PTS  ·  DELIVERIES: %d  ·  BULLSEYES: %d" % [
		int(summary.get("score", 0)), int(summary.get("deliveries", 0)), int(summary.get("bullseyes", 0))
	]
	_meal_row.visible = true
	_start_btn.text = "PLAY STORY MODE"
	_rush_btn.text = "FLY RUSH AGAIN"
	_sync_menu_from_save()
	_menu_overlay.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _resume_game() -> void:
	_is_title_mode = false
	_menu_open = false
	_menu_overlay.visible = false
	get_tree().paused = false
	var dr := get_node_or_null("../Drone") as DroneController
	if dr != null:
		dr._mouse_grace = 0.25
	if not _in_throne and dr != null and not dr.is_mobile_device:
		dr._set_mouse_capture(true)
	elif not _in_throne and dr == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_stunt_popup(title: String, pts_text: String, accent: Color) -> void:
	if _stunt_panel == null: return
	var sb := _make_glass(accent, 14, 0.88)
	sb.border_width_left = 4; sb.border_width_right = 4
	_stunt_panel.add_theme_stylebox_override("panel", sb)
	_stunt_title.text = title
	_stunt_title.add_theme_color_override("font_color", accent)
	_stunt_pts.text = pts_text
	_stunt_panel.modulate.a = 1.0
	_stunt_panel.visible = true
	_stunt_timer = 2.4
