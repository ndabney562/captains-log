extends CanvasLayer
class_name FPVHud

## v0.6.0 Clean Modern Arcade-Sim HUD (Zero Overlaps on Desktop & iPhone)
## - Top-left compact score/battery/rush pill
## - Top-center clear 1-line objective banner (changes gold on Target Lock)
## - Left-side compact radio card with color-shifting panic bar
## - Edge-clamped 3D waypoint indicator (guides you even when target is behind you!)
## - Desktop bottom hint bar auto-hidden on mobile so it never clashes with thumbsticks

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
var _upgrade_panel: PanelContainer
var _upgrade_body: Label
var _stunt_panel: PanelContainer
var _stunt_title: Label
var _stunt_pts: Label
var _stunt_timer: float = 0.0
var _is_perched: bool = false
var _is_target_locked: bool = false
var _is_fpv_cam: bool = false
var _is_mobile: bool = false
var _panic_fill: StyleBoxFlat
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
	_is_mobile = OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android") or OS.has_feature("web_ios") or OS.has_feature("web_android")
	_apply_studio_theme()
	if _is_mobile and bottom_bar != null:
		bottom_bar.visible = false
	_osd_canvas = Control.new()
	_osd_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_osd_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_osd_canvas.draw.connect(_draw_osd_overlay)
	add_child(_osd_canvas)
	_build_upgrade_panel()
	_build_stunt_popup()
	_build_menu_overlay()
	call_deferred("_show_title_screen")

func _make_glass(border_col: Color, radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.10, 0.74)
	sb.border_color = border_col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _apply_studio_theme() -> void:
	top_bar.add_theme_stylebox_override("panel", _make_glass(Color(0.96, 0.68, 0.22, 0.42), 12))
	bottom_bar.add_theme_stylebox_override("panel", _make_glass(Color(0.55, 0.85, 1.0, 0.22), 12))

	var ic_style := _make_glass(Color(0.96, 0.66, 0.22, 0.48), 10)
	ic_style.border_width_left = 3
	intercom_panel.add_theme_stylebox_override("panel", ic_style)

	telemetry_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	telemetry_lbl.add_theme_font_size_override("font_size", 14)

	objective_lbl.add_theme_color_override("font_color", Color(0.45, 1.0, 0.74))
	objective_lbl.add_theme_font_size_override("font_size", 15)
	objective_lbl.add_theme_stylebox_override("normal", _make_glass(Color(0.32, 1.0, 0.68, 0.45), 14))

	intercom_title.add_theme_color_override("font_color", Color(1.0, 0.76, 0.34))
	intercom_title.add_theme_font_size_override("font_size", 11)
	intercom_item.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	intercom_item.add_theme_font_size_override("font_size", 14)
	intercom_quote.add_theme_color_override("font_color", Color(0.82, 0.88, 0.94))
	intercom_quote.add_theme_font_size_override("font_size", 12)

	cargo_lbl.add_theme_color_override("font_color", Color(0.80, 0.90, 0.96, 0.88))
	cargo_lbl.add_theme_font_size_override("font_size", 12)

	toast_lbl.add_theme_font_size_override("font_size", 14)
	toast_lbl.add_theme_stylebox_override("normal", _make_glass(Color(0.65, 0.88, 1.0, 0.38), 12))

	var p_bg := StyleBoxFlat.new()
	p_bg.bg_color = Color(1, 1, 1, 0.14)
	p_bg.set_corner_radius_all(4)
	_panic_fill = StyleBoxFlat.new()
	_panic_fill.bg_color = Color(0.32, 0.92, 0.62)
	_panic_fill.set_corner_radius_all(4)
	panic_bar.add_theme_stylebox_override("background", p_bg)
	panic_bar.add_theme_stylebox_override("fill", _panic_fill)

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
		# Flip to screen edge so player always sees which way to turn
		screen_p = Vector2(vp.x - screen_p.x, vp.y * 0.52)
		if screen_p.x < vp.x * 0.5:
			screen_p.x = 56.0
		else:
			screen_p.x = vp.x - 56.0
	_wp_offscreen = behind or screen_p.x < 48.0 or screen_p.x > vp.x - 48.0 or screen_p.y < 76.0 or screen_p.y > vp.y - 72.0
	_wp_pos = Vector2(clampf(screen_p.x, 56.0, vp.x - 56.0), clampf(screen_p.y, 82.0, vp.y - 78.0))
	var tag: String = ("PICKUP %dm" % dist_m) if _wp_is_pickup else ("DROP %dm" % dist_m)
	if _wp_offscreen:
		tag = ("◀ " + tag) if _wp_pos.x < vp.x * 0.5 else (tag + " ▶")
	_wp_label = tag
	_wp_visible = true

func _draw_osd_overlay() -> void:
	var vp := get_viewport().get_visible_rect().size
	var center := vp * 0.5

	# Minimal, unobtrusive center reticle (only show gentle horizon lines in FPV mode)
	if _is_fpv_cam:
		var col := Color(0.45, 0.98, 0.78, 0.45)
		var pitch_px := _pitch * 70.0
		var cos_r := cos(-_roll * 0.5)
		var sin_r := sin(-_roll * 0.5)
		var rot := func(v: Vector2) -> Vector2:
			return center + Vector2(v.x * cos_r - v.y * sin_r, v.x * sin_r + v.y * cos_r)
		_osd_canvas.draw_line(rot.call(Vector2(-52, pitch_px)), rot.call(Vector2(-20, pitch_px)), col, 1.5, true)
		_osd_canvas.draw_line(rot.call(Vector2(20, pitch_px)), rot.call(Vector2(52, pitch_px)), col, 1.5, true)
		_osd_canvas.draw_circle(center, 2.2, Color(1.0, 0.84, 0.30, 0.85))

	# Clean 3D Projected Waypoint Diamond (edge-clamped if off-screen)
	if _wp_visible:
		var wc: Color = Color(0.32, 1.0, 0.68, 0.95) if _wp_is_pickup else (Color(1.0, 0.88, 0.24, 1.0) if _is_target_locked else Color(1.0, 0.76, 0.28, 0.95))
		var r: float = 10.0 if _is_target_locked else 8.0
		var pts := PackedVector2Array([
			_wp_pos + Vector2(0, -r), _wp_pos + Vector2(r, 0),
			_wp_pos + Vector2(0, r), _wp_pos + Vector2(-r, 0), _wp_pos + Vector2(0, -r)
		])
		_osd_canvas.draw_polyline(pts, wc, 2.2, true)
		var font := ThemeDB.fallback_font
		_osd_canvas.draw_string(font, _wp_pos + Vector2(-48, 24), _wp_label, HORIZONTAL_ALIGNMENT_CENTER, 96, 12, wc)

func update_telemetry(s: Dictionary) -> void:
	_pitch = float(s.get("pitch", 0.0))
	_roll = float(s.get("roll", 0.0))
	_is_perched = bool(s.get("perched", false))
	_is_target_locked = bool(s.get("target_locked", false))
	_is_fpv_cam = (str(s.get("cam_mode", "CHASE")) == "FPV")

	var rush_on: bool = bool(s.get("rush_mode", false))
	var rush_t: float = float(s.get("rush_time", 0.0))
	var batt_i: int = int(s.get("batt", 100.0))
	var wind_f: float = float(s.get("wind", 0.8))

	if rush_on:
		telemetry_lbl.text = "⏱ %.1fs  ·  SCORE %d (×%d)  ·  BATT %d%%" % [rush_t, int(s.get("score", 0)), int(s.get("streak", 1)), batt_i]
		telemetry_lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36) if rush_t < 15.0 else Color(1.0, 0.88, 0.42))
	else:
		telemetry_lbl.text = "SCORE %d (×%d)  ·  BATT %d%%  ·  WIND %.1f" % [int(s.get("score", 0)), int(s.get("streak", 1)), batt_i, wind_f]
		telemetry_lbl.add_theme_color_override("font_color", Color(1.0, 0.44, 0.38) if batt_i < 25 else Color(0.95, 0.98, 1.0))

	intercom_title.text = "● RADIO — REQ #%d" % int(s.get("round", 1))
	intercom_item.text = str(s.get("req_name", ""))
	intercom_quote.text = str(s.get("req_quote", ""))

	var panic_v: float = float(s.get("panic", 8.0))
	panic_bar.value = panic_v
	if _panic_fill != null:
		if panic_v >= 75.0:
			_panic_fill.bg_color = Color(0.98, 0.28, 0.24)
		elif panic_v >= 45.0:
			_panic_fill.bg_color = Color(0.98, 0.68, 0.18)
		else:
			_panic_fill.bg_color = Color(0.28, 0.90, 0.58)

	var carrying := str(s.get("carrying", ""))
	var dp: Vector3 = s.get("drone_pos", Vector3.ZERO)
	var tp: Vector3 = s.get("target_pos", Vector3.ZERO)
	var dist_m: int = int(round(dp.distance_to(tp)))

	if _is_perched:
		objective_lbl.text = "CHARGING (%d%%) — PRESS SPACE OR MOVE TO LAUNCH" % batt_i
		objective_lbl.add_theme_color_override("font_color", Color(0.35, 1.0, 0.72))
	elif carrying.is_empty():
		objective_lbl.text = "PICK UP: %s (%dm)" % [str(s.get("req_name", "")).to_upper(), dist_m]
		objective_lbl.add_theme_color_override("font_color", Color(0.42, 1.0, 0.74))
		if not _is_mobile:
			cargo_lbl.text = "WASD Fly · Mouse/QE Turn · Space/C Alt · Shift Boost · V Cam (%s) · U Upgrades · R Pad · Esc Pause" % str(s.get("cam_mode", "CHASE"))
	elif _is_target_locked:
		objective_lbl.text = "TARGET LOCKED — DROP %s NOW!" % carrying.to_upper()
		objective_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.24))
		if not _is_mobile:
			cargo_lbl.text = "CARRYING: %s (%d%%)  ·  CLICK OR PRESS [F] TO DROP FOR BULLSEYE!" % [carrying.to_upper(), int(s.get("integrity", 100))]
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
	_upgrade_panel.add_theme_stylebox_override("panel", _make_glass(Color(0.32, 1.0, 0.68, 0.55), 10))
	_upgrade_body = Label.new()
	_upgrade_body.add_theme_color_override("font_color", Color(0.92, 0.98, 1.0))
	_upgrade_body.add_theme_font_size_override("font_size", 12)
	_upgrade_panel.add_child(_upgrade_body)
	add_child(_upgrade_panel)

func refresh_upgrade_panel(upgrades: UpgradeManager, score: int, is_open: bool) -> void:
	if _upgrade_panel == null or upgrades == null:
		return
	_upgrade_panel.visible = is_open
	if not is_open:
		return
	var lines: PackedStringArray = [
		"PORCH UPGRADE BENCH  (%d PTS)" % score,
		"Press [1]–[4] to install · [U] to close",
		""
	]
	for item: Dictionary in UpgradeManager.CATALOG:
		var installed: bool = upgrades.has_upgrade(str(item["id"]))
		var tag: String = "[INSTALLED]" if installed else ("[%s] %d pts" % [str(item["key"]), int(item["cost"])])
		lines.append("%s  %s\n    %s" % [tag, str(item["name"]), str(item["desc"])])
	_upgrade_body.text = "\n".join(lines)

func _build_stunt_popup() -> void:
	_stunt_panel = PanelContainer.new()
	_stunt_panel.visible = false
	_stunt_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stunt_panel.position = Vector2(-180, 106)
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
	_menu_overlay.color = Color(0.02, 0.04, 0.07, 0.62)
	_menu_overlay.visible = false
	add_child(_menu_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(460, 0)
	var cstyle := _make_glass(Color(0.96, 0.68, 0.22, 0.65), 16)
	cstyle.content_margin_left = 24; cstyle.content_margin_right = 24
	cstyle.content_margin_top = 18; cstyle.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", cstyle)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	_menu_title = Label.new()
	_menu_title.text = "CAPTAIN'S LOG"
	_menu_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_title.add_theme_font_size_override("font_size", 28)
	_menu_title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.32))
	vb.add_child(_menu_title)

	_menu_sub = Label.new()
	_menu_sub.text = "Homestead Drone Delivery · Fly, Auto-Hook & Drop"
	_menu_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_sub.add_theme_font_size_override("font_size", 13)
	_menu_sub.add_theme_color_override("font_color", Color(0.80, 0.88, 0.96))
	vb.add_child(_menu_sub)

	_menu_stats = Label.new()
	_menu_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_stats.add_theme_font_size_override("font_size", 12)
	_menu_stats.add_theme_color_override("font_color", Color(0.42, 1.0, 0.72))
	vb.add_child(_menu_stats)

	var keys_lbl := Label.new()
	if _is_mobile:
		keys_lbl.text = "Left Thumb: Fly · Right Drag: Turn · ▲/▼ Altitude · DROP at Outhouse"
	else:
		keys_lbl.text = "WASD Fly · Mouse/QE Turn · Space/C Alt · Shift Boost · Click/F Drop · V Cam"
	keys_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys_lbl.add_theme_font_size_override("font_size", 12)
	keys_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.95))
	vb.add_child(keys_lbl)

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
	_start_btn.text = "CAREER FLIGHT"
	_start_btn.custom_minimum_size = Vector2(0, 42)
	_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start_btn.add_theme_font_size_override("font_size", 14)
	_start_btn.pressed.connect(func() -> void:
		if _is_title_mode:
			var md := get_node_or_null("../MissionDirector") as MissionDirector
			if md != null and md.is_rush_mode:
				md.start_mode(false)
		_resume_game()
	)
	launch_row.add_child(_start_btn)

	_rush_btn = Button.new()
	_rush_btn.text = "90s CAPTAIN'S RUSH"
	_rush_btn.custom_minimum_size = Vector2(0, 42)
	_rush_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rush_btn.add_theme_font_size_override("font_size", 14)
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

	var btn_reset := Button.new(); btn_reset.text = "Reset Pad"; btn_reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_reset.pressed.connect(func() -> void:
		var dr := get_node_or_null("../Drone") as DroneController
		if dr != null: dr.reset_to_pad()
		_resume_game()
	)
	row.add_child(btn_reset)

	var btn_weather := Button.new(); btn_weather.text = "Weather"; btn_weather.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_weather.pressed.connect(func() -> void:
		var md := get_node_or_null("../MissionDirector") as MissionDirector
		if md != null: md._apply_weather((md.weather_idx + 1) % 3)
	)
	row.add_child(btn_weather)

	var btn_cam := Button.new(); btn_cam.text = "Switch Cam"; btn_cam.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_cam.pressed.connect(func() -> void:
		var dr := get_node_or_null("../Drone") as DroneController
		if dr != null: dr.cycle_camera_mode()
	)
	row.add_child(btn_cam)

func _add_slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, init_v: float, val_lbl: Label) -> HSlider:
	var hb := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(130, 0)
	lbl.add_theme_font_size_override("font_size", 12)
	hb.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = min_v; sl.max_value = max_v; sl.step = step_v; sl.value = init_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sl)
	val_lbl.custom_minimum_size = Vector2(48, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 12)
	hb.add_child(val_lbl)
	parent.add_child(hb)
	return sl

func _sync_menu_from_save() -> void:
	var md := get_node_or_null("../MissionDirector") as MissionDirector
	if md != null and md.upgrades != null:
		var u: UpgradeManager = md.upgrades
		var rec: String = ("%.1fs" % u.fastest_run_sec) if u.fastest_run_sec < 900.0 else "--"
		_menu_stats.text = "BEST: %d pts  ·  RUSH: %d pts (%d runs)  ·  FASTEST: %s" % [u.best_score, u.best_rush_score, u.best_rush_deliveries, rec]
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
	_menu_title.text = "CAPTAIN'S LOG"
	_start_btn.text = "LAUNCH FLIGHT" if _is_mobile else "LAUNCH FLIGHT  [SPACE]"
	_sync_menu_from_save()
	_menu_overlay.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _open_pause_menu() -> void:
	_is_title_mode = false
	_menu_open = true
	_menu_title.text = "PAUSED"
	_start_btn.text = "RESUME" if _is_mobile else "RESUME  [ESC]"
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
	_start_btn.text = "CAREER FLIGHT"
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
	_stunt_timer = 2.4
