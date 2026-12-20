extends CanvasLayer
class_name FPVHud

## Diegetic Betaflight / DJI O3 FPV On-Screen Display (Godot 4)

@onready var telemetry_lbl: Label = $TopBar/TelemetryLabel
@onready var objective_lbl: Label = $ObjectiveLabel
@onready var intercom_title: Label = $IntercomPanel/VBox/HeaderLabel
@onready var intercom_item: Label = $IntercomPanel/VBox/ItemLabel
@onready var intercom_quote: Label = $IntercomPanel/VBox/QuoteLabel
@onready var panic_bar: ProgressBar = $IntercomPanel/VBox/PanicBar
@onready var cargo_lbl: Label = $BottomBar/CargoLabel
@onready var toast_lbl: Label = $ToastLabel

var _toast_timer: float = 0.0

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_lbl.visible = false

func update_telemetry(s: Dictionary) -> void:
	var volts := 13.2 + (float(s.get("batt", 100.0)) / 100.0) * 3.6
	telemetry_lbl.text = "ALT %.1fm  |  SPD %.1fm/s  |  4S %.1fV (%d%%)  |  RSSI %ddBm  |  WIND %.1fm/s  |  MODE: %s  |  %s  |  SCORE %d (x%d)" % [
		float(s.get("alt", 0.0)),
		float(s.get("spd", 0.0)),
		volts,
		int(s.get("batt", 100.0)),
		int(s.get("rssi", -38)),
		float(s.get("wind", 1.2)),
		str(s.get("mode", "STAB")),
		str(s.get("weather", "GOLDEN HR")),
		int(s.get("score", 0)),
		int(s.get("streak", 1))
	]

	intercom_title.text = "● OUTHOUSE RADIO — REQ #%d" % int(s.get("round", 1))
	intercom_item.text = "%s  (%.2f kg)" % [str(s.get("req_name", "")), float(s.get("req_weight", 0.25))]
	intercom_quote.text = str(s.get("req_quote", ""))
	panic_bar.value = float(s.get("panic", 8.0))

	var carrying := str(s.get("carrying", ""))
	if carrying.is_empty():
		objective_lbl.text = "1. SWOOP OVER %s ON THE SUPPLY TABLE TO AUTO-HOOK" % str(s.get("req_name", "")).to_upper()
		cargo_lbl.text = "MAG-WINCH: EMPTY  |  WASD Fly · Mouse/Q/E Turn · Space/C Alt · Shift Boost · F/Click Drop · M Acro · V Cam · T Weather"
	else:
		objective_lbl.text = "2. DELIVER %s TO THE OUTHOUSE — PRESS [F] OR CLICK TO DROP (CRESCENT VENT = 2x!)" % carrying.to_upper()
		cargo_lbl.text = "CARRYING: %s (%d%% INTACT)  |  Press [F] or Left Click to Release Winch" % [carrying.to_upper(), int(s.get("integrity", 100))]

func show_toast(msg: String, is_alert: bool) -> void:
	toast_lbl.text = msg
	toast_lbl.modulate = Color(1.0, 0.48, 0.48) if is_alert else Color(0.52, 1.0, 0.74)
	toast_lbl.visible = true
	_toast_timer = 3.2
