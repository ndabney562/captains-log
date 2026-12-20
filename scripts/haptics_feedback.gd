extends Node
class_name HapticsFeedback

## Unified iOS/Android Haptics + Bluetooth Gamepad Dual-Motor Rumble (Backbone, Xbox, DualSense)

var enabled: bool = true

func pulse_hook() -> void:
	_trigger(35, 0.65, 0.45, 0.55, 0.08)

func pulse_lock() -> void:
	_trigger(18, 0.35, 0.25, 0.12, 0.045)

func pulse_stunt() -> void:
	_trigger(48, 0.72, 0.60, 0.45, 0.11)

func pulse_delivery(is_bullseye: bool) -> void:
	if is_bullseye:
		_trigger(130, 0.95, 0.85, 0.95, 0.24)
	else:
		_trigger(85, 0.78, 0.65, 0.65, 0.16)

func pulse_alert() -> void:
	_trigger(110, 0.85, 0.35, 0.88, 0.20)

func _trigger(ms: int, amp: float, joy_weak: float, joy_strong: float, joy_dur: float) -> void:
	if not enabled:
		return
	if OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android"):
		Input.vibrate_handheld(ms, amp)
	for dev_id: int in Input.get_connected_joypads():
		Input.start_joy_vibration(dev_id, joy_weak, joy_strong, joy_dur)
