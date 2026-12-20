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
var _is_boosting: bool = false

func _ready() -> void:
	_apply_studio_theme()
	_osd_canvas = Control.new()
	_osd_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_osd_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_osd_canvas.draw.connect(_draw_osd_overlay)
	add_child(_osd_canvas)
	_build_upgrade_panel()
	_build_stunt_popup()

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

	# Vertical Speed / Boost Bar to right of boresight
	var bar_x: float = center.x + 108.0
	var bar_h: float = 92.0
	var fill_t: float = clampf(_speed_cur / 22.0, 0.0, 1.0)
	_osd_canvas.draw_rect(Rect2(bar_x, center.y - bar_h * 0.5, 5.0, bar_h), Color(0.05, 0.08, 0.12, 0.55), true)
	var bar_col: Color = Color(0.22, 0.92, 1.0, 0.92) if _is_boosting else Color(0.42, 1.0, 0.74, 0.82)
	var fh: float = bar_h * fill_t
	_osd_canvas.draw_rect(Rect2(bar_x, center.y + bar_h * 0.5 - fh, 5.0, fh), bar_col, true)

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
	_is_boosting = bool(s.get("boosting", false))
	var volts := 13.2 + (float(s.get("batt", 100.0)) / 100.0) * 3.6
	var carrying_now := str(s.get("carrying", ""))
	var run_str: String = ("  |  RUN %.1fs" % float(s.get("run_timer", 0.0))) if not carrying_now.is_empty() else ""
	telemetry_lbl.text = "ALT %.1fm  |  SPD %.1fm/s  |  4S %.1fV (%d%%)  |  RSSI %ddBm  |  WIND %.1fm/s  |  %s  |  %s%s  |  SCORE %d (x%d)" % [
		float(s.get("alt", 0.0)), _speed_cur, volts, int(s.get("batt", 100.0)),
		int(s.get("rssi", -38)), float(s.get("wind", 1.2)), str(s.get("mode", "STAB")),
		str(s.get("weather", "GOLDEN HR")), run_str, int(s.get("score", 0)), int(s.get("streak", 1))
	]
	intercom_title.text = "● OUTHOUSE RADIO — REQ #%d" % int(s.get("round", 1))
	intercom_item.text = "%s  (%.2f kg)" % [str(s.get("req_name", "")), float(s.get("req_weight", 0.25))]
	intercom_quote.text = str(s.get("req_quote", ""))
	panic_bar.value = float(s.get("panic", 8.0))

	var carrying := str(s.get("carrying", ""))
	if carrying.is_empty():
		objective_lbl.text = "1. SWOOP OVER THE GLOWING %s ON THE TABLE TO AUTO-HOOK" % str(s.get("req_name", "")).to_upper()
		objective_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.74))
		cargo_lbl.text = "MAG-WINCH: READY  |  WASD Fly · Mouse/Q/E Turn · Space/C Alt · Shift Boost · F/Click Drop · U Upgrades · R Reset · M Acro · V Cam · T Weather"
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
