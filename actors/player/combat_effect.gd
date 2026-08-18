class_name PlayerCombatEffect
extends Area2D

enum Kind { MELEE_HITBOX, PROJECTILE }

var kind := Kind.MELEE_HITBOX
var damage := 0.0
var lifetime_seconds := 0.16
var movement_velocity := Vector2.ZERO
var restores_energy := false
var control_seconds := 0.0
var can_interrupt := false
var source_player: Player
var _elapsed := 0.0
var _hit_targets: Dictionary = {}


func configure(
	next_kind: Kind,
	next_damage: float,
	next_lifetime_seconds: float,
	next_movement_velocity: Vector2,
	next_restores_energy: bool,
	next_source_player: Player,
	next_control_seconds := 0.0,
	next_can_interrupt := false
) -> void:
	kind = next_kind
	damage = next_damage
	lifetime_seconds = next_lifetime_seconds
	movement_velocity = next_movement_velocity
	restores_energy = next_restores_energy
	source_player = next_source_player
	control_seconds = maxf(0.0, next_control_seconds)
	can_interrupt = next_can_interrupt
	monitoring = true
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_target_entered)
	area_entered.connect(_on_target_entered)
	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	if kind == Kind.PROJECTILE:
		var circle := CircleShape2D.new()
		circle.radius = 10.0
		collision.shape = circle
	else:
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(54.0, 36.0)
		collision.shape = rectangle
	add_child(collision)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if kind == Kind.PROJECTILE:
		global_position += movement_velocity * delta
	if _elapsed >= lifetime_seconds:
		queue_free()


func _on_target_entered(target: Node) -> void:
	if target == source_player or (source_player != null and source_player.is_ancestor_of(target)):
		return
	var combat_target := _resolve_combat_target(target)
	if combat_target == null or combat_target == source_player or _hit_targets.has(combat_target):
		return
	_hit_targets[combat_target] = true
	if combat_target.has_method("take_damage"):
		combat_target.call("take_damage", damage, source_player)
	if control_seconds > 0.0 and combat_target.has_method("apply_control"):
		combat_target.call("apply_control", control_seconds)
	if can_interrupt and combat_target.has_method("interrupt_action"):
		combat_target.call("interrupt_action")
	if restores_energy and source_player != null:
		source_player.on_melee_hit(combat_target)
	if kind == Kind.PROJECTILE:
		queue_free()


func _resolve_combat_target(collision_node: Node) -> Node:
	var candidate: Node = collision_node
	while candidate != null:
		if candidate.has_method("take_damage") or candidate.has_method("apply_control") or candidate.has_method("interrupt_action"):
			return candidate
		candidate = candidate.get_parent()
	return null
