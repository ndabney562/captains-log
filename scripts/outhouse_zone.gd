extends Node3D
class_name OuthouseZone

## Outhouse Delivery Detector — Standard Drop Zone + Crescent-Moon Vent 2x Skill Shot
## Also drives frantic door-rattling animation as occupant panic climbs.

signal payload_delivered(item: PayloadItem, is_skill_shot: bool)

@onready var drop_area: Area3D = $DropArea
@onready var crescent_area: Area3D = $CrescentVentArea
@onready var door_pivot: Node3D = $DoorPivot

var panic_level: float = 0.0
var _time: float = 0.0

func _ready() -> void:
	drop_area.body_entered.connect(_on_drop_entered)
	crescent_area.body_entered.connect(_on_crescent_entered)

func _process(delta: float) -> void:
	_time += delta
	if panic_level > 55.0 and door_pivot != null:
		var intensity := (panic_level - 55.0) / 45.0
		door_pivot.rotation.y = sin(_time * 32.0) * 0.03 * intensity
	elif door_pivot != null:
		door_pivot.rotation.y = lerpf(door_pivot.rotation.y, 0.0, delta * 8.0)

func _on_crescent_entered(body: Node3D) -> void:
	if body is PayloadItem and not body.is_carried:
		payload_delivered.emit(body, true)

func _on_drop_entered(body: Node3D) -> void:
	if body is PayloadItem and not body.is_carried:
		payload_delivered.emit(body, false)
