class_name AbilityData
extends Resource

enum Form { MELEE, RANGED }

@export var id: StringName
@export var form: Form
@export var cooldown_seconds := 0.0
@export var energy_cost := 0
@export var damage_multiplier := 1.0
@export var control_seconds := 0.0
@export var can_interrupt := false
