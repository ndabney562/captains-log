extends Node3D
class_name OuthouseZone

## Outhouse Delivery Detector — Standard Drop Zone + Crescent-Moon Vent 2x Skill Shot
## Drives frantic door-rattling, high-panic whole-outhouse tremble, and delivery lantern flash.

signal payload_delivered(item: PayloadItem, is_skill_shot: bool)

@onready var drop_area: Area3D = $DropArea
@onready var crescent_area: Area3D = $CrescentVentArea
@onready var door_pivot: Node3D = $DoorPivot
@onready var outhouse_body: Node3D = get_node_or_null("OuthouseBody") as Node3D
@onready var lantern: OmniLight3D = get_node_or_null("OuthouseLantern") as OmniLight3D

var panic_level: float = 0.0
var _time: float = 0.0
var _body_base_pos: Vector3 = Vector3.ZERO
var _lantern_base_energy: float = 1.6
var _lantern_base_color: Color = Color(1.0, 0.72, 0.36)
var _flash_timer: float = 0.0
var _flash_color: Color = Color(1.0, 0.85, 0.3)

func _ready() -> void:
	drop_area.body_entered.connect(_on_drop_entered)
	crescent_area.body_entered.connect(_on_crescent_entered)
	if outhouse_body != null:
		_body_base_pos = outhouse_body.position
	if lantern != null:
		_lantern_base_energy = lantern.light_energy
		_lantern_base_color = lantern.light_color

func flash_delivery_lantern(is_skill_shot: bool) -> void:
	_flash_timer = 1.0
	_flash_color = Color(1.0, 0.86, 0.25) if is_skill_shot else Color(0.42, 1.0, 0.68)

func _process(delta: float) -> void:
	_time += delta
	if panic_level > 55.0 and door_pivot != null:
		var intensity: float = (panic_level - 55.0) / 45.0
		door_pivot.rotation.y = sin(_time * 32.0) * 0.03 * intensity
	elif door_pivot != null:
		door_pivot.rotation.y = lerpf(door_pivot.rotation.y, 0.0, delta * 8.0)

	# Whole-outhouse structural tremble at critical panic (> 72%)
	if outhouse_body != null:
		if panic_level > 72.0:
			var quake: float = clampf((panic_level - 72.0) / 28.0, 0.0, 1.0)
			var jx: float = sin(_time * 47.0) * 0.018 * quake
			var jz: float = cos(_time * 53.0) * 0.012 * quake
			outhouse_body.position = _body_base_pos + Vector3(jx, 0.0, jz)
			outhouse_body.rotation.z = sin(_time * 38.0) * 0.014 * quake
		else:
			outhouse_body.position = outhouse_body.position.lerp(_body_base_pos, delta * 10.0)
			outhouse_body.rotation.z = lerpf(outhouse_body.rotation.z, 0.0, delta * 10.0)

	# Delivery confirmation lantern flash decay
	if lantern != null:
		if _flash_timer > 0.0:
			_flash_timer = maxf(0.0, _flash_timer - delta * 1.15)
			lantern.light_energy = lerpf(_lantern_base_energy, _lantern_base_energy + 4.8, _flash_timer)
			lantern.light_color = _lantern_base_color.lerp(_flash_color, _flash_timer)
		else:
			lantern.light_energy = lerpf(lantern.light_energy, _lantern_base_energy, delta * 6.0)
			lantern.light_color = lantern.light_color.lerp(_lantern_base_color, delta * 6.0)

func _on_crescent_entered(body: Node3D) -> void:
	if body is PayloadItem and not body.is_carried:
		payload_delivered.emit(body, true)

func _on_drop_entered(body: Node3D) -> void:
	if body is PayloadItem and not body.is_carried:
		payload_delivered.emit(body, false)
