extends CanvasLayer
class_name FPVHud

## Studio Dark-Glass Betaflight / DJI O3 FPV OSD (Godot 4)
## Programmatically styles panels, draws live Artificial Horizon + 3D Projected Waypoint Diamond!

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
var _wp_label: String = ""
var _wp_is_pickup: bool = true
var _upgrade_panel: PanelContainer
var _upgrade_body: Label
var _stunt_panel: PanelContainer
var _stunt_title: Label
var _stunt_pts: Label
var _stunt_timer: float = 0.0
var _speed_cur: float = 0.0
var _alt_cur: float = 2.0
var _yaw_cur: float = 0.0
var _target_bearing: float = 0.0
var _is_perched: bool = false
var _is_boosting: bool = false
var _menu_overlay: ColorRect
var _menu_title: Label
var _menu_sub: Label
var _menu_stats: Label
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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_apply_studio_theme()
	_osd_canvas = Control.new()
	_osd_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_osd_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_osd_canvas.draw.connect(_draw_osd_overlay)
	add_child(_osd_canvas)
	_build_upgrade_panel()
	_build_stunt_popup()
	_build_menu_overlay()
	call_deferred("_show_title_screen")

func _make_glass(border_col: Color, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.09, 0.72)
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb

func _apply_studio_theme() -> void:
	top_bar.add_theme_stylebox_override("panel", _make_glass(Color(0.55, 0.85, 1.0, 0.30)))
	bottom_bar.add_theme_stylebox_override("panel", _make_glass(Color(0.55, 0.85, 1.0, 0.25)))

	var ic_style := _make_glass(Color(1.0, 0.68, 0.25, 0.55), 10)
	ic_style.border_width_left = 4
	intercom_panel.add_theme_stylebox_override("panel", ic_style)

	telemetry_lbl.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	telemetry_lbl.add_theme_font_size_override("font_size", 14)
	objective_lbl.add_theme_color_override("font_color", Color(0.48, 1.0, 0.76))
	objective_lbl.add_theme_font_size_override("font_size", 15)
	objective_lbl.add_theme_stylebox_override("normal", _make_glass(Color(0.32, 1.0, 0.68, 0.42), 16))
	intercom_title.add_theme_color_override("font_color", Color(1.0, 0.72, 0.36))
	intercom_item.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	intercom_item.add_theme_font_size_override("font_size", 16)
	intercom_quote.add_theme_color_override("font_color", Color(0.80, 0.88, 0.94))
	cargo_lbl.add_theme_color_override("font_color", Color(0.82, 0.94, 1.0))
	toast_lbl.add_theme_font_size_override("font_size", 16)
	toast_lbl.add_theme_stylebox_override("normal", _make_glass(Color(0.65, 0.88, 1.0, 0.35), 14))

	var p_bg := StyleBoxFlat.new()
	p_bg.bg_color = Color(1, 1, 1, 0.14)
	p_bg.set_corner_radius_all(4)
	var p_fill := StyleBoxFlat.new()
	p_fill.bg_color = Color(0.96, 0.42, 0.24)
	p_fill.set_corner_radius_all(4)
	panic_bar.add_theme_stylebox_override("background", p_bg)
	panic_bar.add_theme_stylebox_override("fill", p_fill)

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
	var cam := get_viewport().get_camera_3d()
	var mission := get_node_or_null("../MissionDirector") as MissionDirector
	var drone := get_node_or_null("../Drone") as DroneController
	if cam == null or mission == null or drone == null:
		_wp_visible = false
		return

	var target_pos: Vector3
	if drone.carried_item != null:
		target_pos = Vector3(0.0, 1.9, -38.5)
		_wp_is_pickup = false
	elif mission.current_req != null:
		target_pos = mission.current_req.global_position + Vector3(0.0, 0.4, 0.0)
		_wp_is_pickup = true
	else:
		_wp_visible = false
		return

	if cam.is_position_behind(target_pos):
		_wp_visible = false
		return
	var screen_p := cam.unproject_position(target_pos)
	var vp := get_viewport().get_visible_rect().size
	_wp_pos = Vector2(clampf(screen_p.x, 48.0, vp.x - 48.0), clampf(screen_p.y, 96.0, vp.y - 84.0))
	var dist_m := int(round(drone.global_position.distance_to(target_pos)))
	_wp_label = ("AUTO-HOOK %dm" % dist_m) if _wp_is_pickup else ("OUTHOUSE %dm" % dist_m)
	_wp_visible = true

func _draw_osd_overlay() -> void:
	var vp := get_viewport().get_visible_rect().size
	var center := vp * 0.5
	var col := Color(0.45, 0.98, 0.78, 0.72)

	# Artificial Horizon rotated by roll & shifted by pitch
	var pitch_px := _pitch * 120.0
	var cos_r := cos(-_roll)
	var sin_r := sin(-_roll)
	var rot := func(v: Vector2) -> Vector2:
		return center + Vector2(v.x * cos_r - v.y * sin_r, v.x * sin_r + v.y * cos_r)

	_osd_canvas.draw_line(rot.call(Vector2(-72, pitch_px)), rot.call(Vector2(-24, pitch_px)), col, 1.8, true)
	_osd_canvas.draw_line(rot.call(Vector2(24, pitch_px)), rot.call(Vector2(72, pitch_px)), col, 1.8, true)
	_osd_canvas.draw_line(rot.call(Vector2(-32, pitch_px - 24)), rot.call(Vector2(-14, pitch_px - 24)), Color(col, 0.45), 1.2, true)
	_osd_canvas.draw_line(rot.call(Vector2(14, pitch_px - 24)), rot.call(Vector2(32, pitch_px - 24)), Color(col, 0.45), 1.2, true)
	_osd_canvas.draw_line(rot.call(Vector2(-32, pitch_px + 24)), rot.call(Vector2(-14, pitch_px + 24)), Color(col, 0.45), 1.2, true)
	_osd_canvas.draw_line(rot.call(Vector2(14, pitch_px + 24)), rot.call(Vector2(32, pitch_px + 24)), Color(col, 0.45), 1.2, true)

	# Fixed Center Boresight
	_osd_canvas.draw_circle(center, 2.2, Color(1.0, 0.82, 0.30, 0.95))
	_osd_canvas.draw_line(center + Vector2(-14, 0), center + Vector2(-5, 0), Color(1, 1, 1, 0.85), 1.8)
	_osd_canvas.draw_line(center + Vector2(5, 0), center + Vector2(14, 0), Color(1, 1, 1, 0.85), 1.8)

	# Vertical AGL Altitude Tape to left of boresight
	var alt_x: float = center.x - 113.0
	var alt_h: float = 92.0
	var alt_t: float = clampf(_alt_cur / 14.0, 0.0, 1.0)
	_osd_canvas.draw_rect(Rect2(alt_x, center.y - alt_h * 0.5, 5.0, alt_h), Color(0.05, 0.08, 0.12, 0.55), true)
	var alt_col: Color = Color(1.0, 0.72, 0.28, 0.92) if _alt_cur < 1.2 else Color(0.62, 0.92, 1.0, 0.85)
	var ah: float = alt_h * alt_t
	_osd_canvas.draw_rect(Rect2(alt_x, center.y + alt_h * 0.5 - ah, 5.0, ah), alt_col, true)

	# Vertical Speed / Boost Bar to right of boresight
	var bar_x: float = center.x + 108.0
	var bar_h: float = 92.0
	var fill_t: float = clampf(_speed_cur / 22.0, 0.0, 1.0)
	_osd_canvas.draw_rect(Rect2(bar_x, center.y - bar_h * 0.5, 5.0, bar_h), Color(0.05, 0.08, 0.12, 0.55), true)
	var bar_col: Color = Color(0.22, 0.92, 1.0, 0.92) if _is_boosting else Color(0.42, 1.0, 0.74, 0.82)
	var fh: float = bar_h * fill_t
	_osd_canvas.draw_rect(Rect2(bar_x, center.y + bar_h * 0.5 - fh, 5.0, fh), bar_col, true)

	# Top 360-Degree Compass Heading Strip with Target Bearing Chevron
	var comp_w: float = 340.0
	var comp_y: float = 48.0
	var comp_x0: float = center.x - comp_w * 0.5
	_osd_canvas.draw_rect(Rect2(comp_x0, comp_y - 12.0, comp_w, 22.0), Color(0.04, 0.06, 0.09, 0.62), true)
	var heading_deg: float = fposmod(-rad_to_deg(_yaw_cur), 360.0)
	var px_per_deg: float = comp_w / 120.0
	var font_c := ThemeDB.fallback_font
	var cardinals: Dictionary = {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	for deg_step in range(0, 360, 15):
		var diff: float = fposmod(float(deg_step) - heading_deg + 540.0, 360.0) - 180.0
		if absf(diff) > 58.0:
			continue
		var tx: float = center.x + diff * px_per_deg
		var is_card: bool = cardinals.has(deg_step)
		_osd_canvas.draw_line(Vector2(tx, comp_y + 4.0), Vector2(tx, comp_y + (9.0 if is_card else 7.0)), Color(0.75, 0.90, 1.0, 0.7 if is_card else 0.35), 1.4)
		if is_card:
			_osd_canvas.draw_string(font_c, Vector2(tx - 10.0, comp_y + 2.0), str(cardinals[deg_step]), HORIZONTAL_ALIGNMENT_CENTER, 20, 11, Color(0.88, 0.96, 1.0, 0.9))

	# Target Bearing Pip on Compass
	var tgt_deg: float = fposmod(-rad_to_deg(_target_bearing), 360.0)
	var t_diff: float = clampf(fposmod(tgt_deg - heading_deg + 540.0, 360.0) - 180.0, -56.0, 56.0)
	var pip_x: float = center.x + t_diff * px_per_deg
	var pip_col: Color = Color(0.32, 1.0, 0.68, 0.95) if _wp_is_pickup else Color(1.0, 0.82, 0.28, 0.95)
	_osd_canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(pip_x, comp_y + 10.0), Vector2(pip_x - 5.0, comp_y + 16.0), Vector2(pip_x + 5.0, comp_y + 16.0)
	]), pip_col)

	# 3D Projected Waypoint Diamond
	if _wp_visible:
		var wc := Color(0.32, 1.0, 0.68, 0.95) if _wp_is_pickup else Color(1.0, 0.82, 0.28, 0.95)
		var r := 9.0
		var pts := PackedVector2Array([
			_wp_pos + Vector2(0, -r), _wp_pos + Vector2(r, 0),
			_wp_pos + Vector2(0, r), _wp_pos + Vector2(-r, 0), _wp_pos + Vector2(0, -r)
		])
		_osd_canvas.draw_polyline(pts, wc, 2.2, true)
		var font := ThemeDB.fallback_font
		_osd_canvas.draw_string(font, _wp_pos + Vector2(-42, 24), _wp_label, HORIZONTAL_ALIGNMENT_CENTER, 90, 12, wc)

func update_telemetry(s: Dictionary) -> void:
	_pitch = float(s.get("pitch", 0.0))
	_roll = float(s.get("roll", 0.0))
	_speed_cur = float(s.get("spd", 0.0))
	_alt_cur = float(s.get("alt", 0.0))
	_yaw_cur = float(s.get("yaw", 0.0))
	_is_perched = bool(s.get("perched", false))
	_is_boosting = bool(s.get("boosting", false))
	var dp: Vector3 = s.get("drone_pos", Vector3.ZERO)
	var tp: Vector3 = s.get("target_pos", Vector3.ZERO)
	_target_bearing = atan2(-(tp.x - dp.x), -(tp.z - dp.z))
	var volts := 13.2 + (float(s.get("batt", 100.0)) / 100.0) * 3.6
	var carrying_now := str(s.get("carrying", ""))
	var rush_on: bool = bool(s.get("rush_mode", false))
	var rush_t: float = float(s.get("rush_time", 0.0))
	var rush_str: String = ("  |  ⏱ RUSH %.1fs" % rush_t) if rush_on else ""
	var run_str: String = ("  |  RUN %.1fs" % float(s.get("run_timer", 0.0))) if not carrying_now.is_empty() else ""
	telemetry_lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36) if (rush_on and rush_t < 15.0) else Color(0.92, 0.98, 1.0))
	telemetry_lbl.text = "ALT %.1fm  |  SPD %.1fm/s  |  4S %.1fV (%d%%)  |  RSSI %ddBm  |  WIND %.1fm/s  |  %s  |  %s%s%s  |  SCORE %d (x%d)" % [
		float(s.get("alt", 0.0)), _speed_cur, volts, int(s.get("batt", 100.0)),
		int(s.get("rssi", -38)), float(s.get("wind", 1.2)), str(s.get("mode", "STAB")),
		str(s.get("weather", "GOLDEN HR")), rush_str, run_str, int(s.get("score", 0)), int(s.get("streak", 1))
	]
	intercom_title.text = "● OUTHOUSE RADIO — REQ #%d" % int(s.get("round", 1))
	intercom_item.text = "%s  (%.2f kg)" % [str(s.get("req_name", "")), float(s.get("req_weight", 0.25))]
	intercom_quote.text = str(s.get("req_quote", ""))
	panic_bar.value = float(s.get("panic", 8.0))

	var carrying := str(s.get("carrying", ""))
	if _is_perched:
		objective_lbl.text = "PERCHED ON CHARGING PAD (%d%%) — TAP [SPACE] OR [WASD] TO LAUNCH" % int(s.get("batt", 100.0))
		objective_lbl.add_theme_color_override("font_color", Color(0.35, 1.0, 0.72))
	elif carrying.is_empty():
		objective_lbl.text = "1. SWOOP OVER THE GLOWING %s ON THE TABLE TO AUTO-HOOK" % str(s.get("req_name", "")).to_upper()
		objective_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.74))
		cargo_lbl.text = "MAG-WINCH: READY  |  WASD Fly · Mouse/Q/E Turn · Space Up · C/Ctrl/Z/RClick Down · Shift Boost · F/Click Drop · U Upgrades · R Reset · M Acro · V Cam · T Weather"
	else:
		objective_lbl.text = "2. DELIVER %s TO THE OUTHOUSE — PRESS [F] OR CLICK TO DROP (CRESCENT VENT = 2x!)" % carrying.to_upper()
		objective_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.34))
		cargo_lbl.text = "CARRYING: %s (%d%% INTACT)  |  Click or Press [F] at Outhouse to Release" % [carrying.to_upper(), int(s.get("integrity", 100))]

func show_toast(msg: String, is_alert: bool) -> void:
	toast_lbl.text = msg
	toast_lbl.modulate = Color(1.0, 0.48, 0.48) if is_alert else Color(0.52, 1.0, 0.74)
	toast_lbl.visible = true
	_toast_timer = 3.2

func _build_upgrade_panel() -> void:
	_upgrade_panel = PanelContainer.new()
	_upgrade_panel.visible = false
	_upgrade_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_upgrade_panel.position = Vector2(20, 120)
	_upgrade_panel.custom_minimum_size = Vector2(410, 0)
	_upgrade_panel.add_theme_stylebox_override("panel", _make_glass(Color(0.32, 1.0, 0.68, 0.55), 10))
	_upgrade_body = Label.new()
	_upgrade_body.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	_upgrade_body.add_theme_font_size_override("font_size", 13)
	_upgrade_panel.add_child(_upgrade_body)
	add_child(_upgrade_panel)

func refresh_upgrade_panel(upgrades: UpgradeManager, score: int, is_open: bool) -> void:
	if _upgrade_panel == null or upgrades == null:
		return
	_upgrade_panel.visible = is_open
	if not is_open:
		return
	var lines: PackedStringArray = [
		"PORCH UPGRADE BENCH  (AVAILABLE: %d PTS)" % score,
		"Press [1]–[4] to install · [U] to close",
		""
	]
	for item: Dictionary in UpgradeManager.CATALOG:
		var installed: bool = upgrades.has_upgrade(str(item["id"]))
		var tag: String = "[INSTALLED]" if installed else ("[%s] %d pts" % [str(item["key"]), int(item["cost"])])
		lines.append("%s  %s\n    %s" % [tag, str(item["name"]), str(item["desc"])])
	lines.append("")
	var rec_str: String = ("%.1fs" % upgrades.fastest_run_sec) if upgrades.fastest_run_sec < 900.0 else "--"
	lines.append("BEST: %d pts | STREAK: x%d | RUNS: %d | FASTEST: %s" % [
		upgrades.best_score, upgrades.best_streak, upgrades.total_deliveries, rec_str
	])
	_upgrade_body.text = "\n".join(lines)

func _build_stunt_popup() -> void:
	_stunt_panel = PanelContainer.new()
	_stunt_panel.visible = false
	_stunt_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stunt_panel.position = Vector2(-190, 148)
	_stunt_panel.custom_minimum_size = Vector2(380, 0)
	_stunt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_stunt_title = Label.new()
	_stunt_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stunt_title.add_theme_font_size_override("font_size", 20)
	_stunt_pts = Label.new()
	_stunt_pts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stunt_pts.add_theme_font_size_override("font_size", 15)
	_stunt_pts.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	vbox.add_child(_stunt_title)
	vbox.add_child(_stunt_pts)
	_stunt_panel.add_child(vbox)
	add_child(_stunt_panel)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _menu_open and _is_title_mode and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER):
			_resume_game()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
			if _menu_open:
				_resume_game()
			else:
				_open_pause_menu()
			get_viewport().set_input_as_handled()

func _build_menu_overlay() -> void:
	_menu_overlay = ColorRect.new()
	_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.color = Color(0.02, 0.04, 0.06, 0.56)
	_menu_overlay.visible = false
	add_child(_menu_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	var cstyle := _make_glass(Color(1.0, 0.72, 0.28, 0.65), 14)
	cstyle.content_margin_left = 28; cstyle.content_margin_right = 28
	cstyle.content_margin_top = 24; cstyle.content_margin_bottom = 24
	card.add_theme_stylebox_override("panel", cstyle)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	_menu_title = Label.new()
	_menu_title.text = "OUTHOUSE AIRLIFT"
	_menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_title.add_theme_font_size_override("font_size", 32)
	_menu_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36))
	vb.add_child(_menu_title)

	_menu_sub = Label.new()
	_menu_sub.text = "Tactical Homestead FPV Supply Simulator · Godot 4.8 Forward+"
	_menu_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_sub.add_theme_font_size_override("font_size", 13)
	_menu_sub.add_theme_color_override("font_color", Color(0.76, 0.88, 0.96))
	vb.add_child(_menu_sub)

	_menu_stats = Label.new()
	_menu_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_stats.add_theme_font_size_override("font_size", 13)
	_menu_stats.add_theme_color_override("font_color", Color(0.45, 1.0, 0.74))
	vb.add_child(_menu_stats)

	var keys_lbl := Label.new()
	keys_lbl.text = "WASD Fly · Mouse/Q/E Turn · Space Up · C/Ctrl/Z/RClick Down · Shift Boost · F/Click Drop\nV Chase Cam · M Acro Mode · U Upgrades · T Weather · R Reset · Esc Pause"
	keys_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys_lbl.add_theme_font_size_override("font_size", 12)
	keys_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.95))
	vb.add_child(keys_lbl)

	# Sliders: Mouse Sensitivity, Base FOV, Master Volume
	_sens_val = Label.new(); _sens_slider = _add_slider_row(vb, "Mouse Sensitivity", 0.3, 2.5, 0.05, 1.0, _sens_val)
	_sens_slider.value_changed.connect(_on_settings_changed)

	_fov_val = Label.new(); _fov_slider = _add_slider_row(vb, "FPV Field of View", 75.0, 115.0, 1.0, 88.0, _fov_val)
	_fov_slider.value_changed.connect(_on_settings_changed)

	_vol_val = Label.new(); _vol_slider = _add_slider_row(vb, "Master Volume", 0.0, 1.0, 0.05, 0.85, _vol_val)
	_vol_slider.value_changed.connect(_on_settings_changed)

	var launch_row := HBoxContainer.new()
	launch_row.add_theme_constant_override("separation", 10)
	vb.add_child(launch_row)

	_start_btn = Button.new()
	_start_btn.text = "CAREER FLIGHT  [SPACE]"
	_start_btn.custom_minimum_size = Vector2(0, 44)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.add_theme_font_size_override("font_size", 15)
	_start_btn.pressed.connect(func() -> void:
		if _is_title_mode:
			var md := get_node_or_null("../MissionDirector") as MissionDirector
			if md != null and md.is_rush_mode:
				md.start_mode(false)
		_resume_game()
	)
	launch_row.add_child(_start_btn)

	_rush_btn = Button.new()
	_rush_btn.text = "90s OUTHOUSE RUSH"
	_rush_btn.custom_minimum_size = Vector2(0, 44)
	_rush_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rush_btn.add_theme_font_size_override("font_size", 15)
	_rush_btn.pressed.connect(func() -> void:
		var md := get_node_or_null("../MissionDirector") as MissionDirector
		if md != null:
			md.start_mode(true)
		_resume_game()
	)
	launch_row.add_child(_rush_btn)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	vb.add_child(row)

	var btn_reset := Button.new(); btn_reset.text = "Reset Pad (R)"; btn_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_reset.pressed.connect(func() -> void:
		var dr := get_node_or_null("../Drone") as DroneController
		if dr != null: dr.reset_to_pad()
		_resume_game()
	)
	row.add_child(btn_reset)

	var btn_weather := Button.new(); btn_weather.text = "Cycle Weather (T)"; btn_weather.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_weather.pressed.connect(func() -> void:
		var md := get_node_or_null("../MissionDirector") as MissionDirector
		if md != null: md._apply_weather((md.weather_idx + 1) % 3)
	)
	row.add_child(btn_weather)

	var btn_quit := Button.new(); btn_quit.text = "Quit"; btn_quit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_quit.pressed.connect(func() -> void: get_tree().quit())
	row.add_child(btn_quit)

func _add_slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, init_v: float, val_lbl: Label) -> HSlider:
	var hb := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(150, 0)
	lbl.add_theme_font_size_override("font_size", 13)
	hb.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = min_v; sl.max_value = max_v; sl.step = step_v; sl.value = init_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sl)
	val_lbl.custom_minimum_size = Vector2(54, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 13)
	hb.add_child(val_lbl)
	parent.add_child(hb)
	return sl

func _sync_menu_from_save() -> void:
	var md := get_node_or_null("../MissionDirector") as MissionDirector
	if md != null and md.upgrades != null:
		var u: UpgradeManager = md.upgrades
		var rec: String = ("%.1fs" % u.fastest_run_sec) if u.fastest_run_sec < 900.0 else "--"
		_menu_stats.text = "CAREER BEST: %d pts  |  RUSH BEST: %d pts (%d runs)  |  FASTEST: %s" % [u.best_score, u.best_rush_score, u.best_rush_deliveries, rec]
		_sens_slider.set_value_no_signal(u.mouse_sens_mult)
		_fov_slider.set_value_no_signal(u.base_fov)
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
		dr.mouse_sensitivity = 0.0025 * _sens_slider.value
		dr.base_fov = _fov_slider.value
	var db: float = linear_to_db(maxf(0.001, _vol_slider.value))
	AudioServer.set_bus_volume_db(0, -80.0 if _vol_slider.value <= 0.01 else db)

func _show_title_screen() -> void:
	_is_title_mode = true
	_menu_open = true
	_menu_title.text = "OUTHOUSE AIRLIFT"
	_start_btn.text = "LAUNCH FLIGHT  [SPACE]"
	_sync_menu_from_save()
	_menu_overlay.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _open_pause_menu() -> void:
	_is_title_mode = false
	_menu_open = true
	_menu_title.text = "FLIGHT PAUSED"
	_start_btn.text = "RESUME FLIGHT  [ESC]"
	_sync_menu_from_save()
	_menu_overlay.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func show_rush_debrief(summary: Dictionary) -> void:
	_is_title_mode = true
	_menu_open = true
	var is_rec: bool = bool(summary.get("is_new_best", false))
	_menu_title.text = "NEW RUSH RECORD!" if is_rec else "OUTHOUSE RUSH COMPLETE"
	_menu_sub.text = "SCORE: %d PTS  ·  DELIVERIES: %d  ·  CRESCENT BULLSEYES: %d" % [
		int(summary.get("score", 0)), int(summary.get("deliveries", 0)), int(summary.get("bullseyes", 0))
	]
	_start_btn.text = "SWITCH TO CAREER"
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
	if dr == null or not dr.is_mobile_device:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func show_stunt_popup(title: String, pts_text: String, accent: Color) -> void:
	if _stunt_panel == null:
		return
	var sb := _make_glass(accent, 12)
	sb.border_width_left = 4
	sb.border_width_right = 4
	_stunt_panel.add_theme_stylebox_override("panel", sb)
	_stunt_title.text = title
	_stunt_title.add_theme_color_override("font_color", accent)
	_stunt_pts.text = pts_text
	_stunt_panel.modulate.a = 1.0
	_stunt_panel.visible = true
	_stunt_timer = 2.6
