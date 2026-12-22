extends RigidBody3D
class_name PayloadItem

## Physical Supply Payload (Toilet Paper, Plunger, Phone+Charger, Bug Spray, Hot Coffee)
## Tracks integrity, tilt-spill, rain soak, fragile impacts, and mud puddle ruin state.

signal ruined(item: PayloadItem, reason: String)

@export var item_id: String = "tp"
@export var display_name: String = "Toilet Paper (2-Ply)"
@export var item_mass_kg: float = 0.25
@export var is_fragile: bool = false
@export var is_spillable: bool = false
@export var is_water_sensitive: bool = true

var integrity: float = 100.0
var is_carried: bool = false
var is_on_table: bool = true
var home_transform: Transform3D

func _ready() -> void:
	mass = item_mass_kg
	home_transform = global_transform
	freeze = true
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	visibility_changed.connect(_match_collision)

func attach_to_drone() -> void:
	is_carried = true
	is_on_table = false
	freeze = true
	collision_layer = 0
	collision_mask = 0

func release_with_velocity(drone_vel: Vector3) -> void:
	is_carried = false
	is_on_table = false
	collision_layer = 2
	collision_mask = 1
	freeze = false
	linear_velocity = drone_vel

func respawn_to_table() -> void:
	is_carried = false
	is_on_table = true
	integrity = 100.0
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = home_transform
	_match_collision()

## An item that is put away is not there to bump into either.
func _match_collision() -> void:
	if is_carried: return
	collision_layer = 2 if visible else 0
	collision_mask = 1 if visible else 0

func tick_carried(delta: float, bank_deg: float, is_raining: bool) -> void:
	if not is_carried:
		return
	if is_spillable and bank_deg > 28.0:
		integrity = maxf(0.0, integrity - (bank_deg - 26.0) * delta * 1.4)
		if integrity <= 0.0:
			ruined.emit(self, "The coffee is on the lawn. There is another one on the table.")
			respawn_to_table()
			return
	if is_raining and is_water_sensitive:
		integrity = maxf(0.0, integrity - delta * 2.8)
		if integrity <= 0.0:
			ruined.emit(self, "%s: soaked through. There is a dry one on the table." % display_name)
			respawn_to_table()

func ruin_in_mud() -> void:
	integrity = 0.0
	ruined.emit(self, "%s: in the mud." % display_name)
	respawn_to_table()

func _on_body_entered(_body: Node) -> void:
	if is_carried or is_on_table:
		return
	var impact := linear_velocity.length()
	if is_fragile and impact > 4.2:
		integrity = maxf(0.0, integrity - impact * 12.0)
		if integrity < 35.0:
			ruined.emit(self, "%s: in pieces. There is another one on the table." % display_name)
			respawn_to_table()
