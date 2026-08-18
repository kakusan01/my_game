class_name EnemyProjectile
extends Area2D

var damage := 6.0
var lifetime_seconds := 1.4
var movement_velocity := Vector2.ZERO
var source_enemy: Enemy
var _elapsed := 0.0
var _hit_targets: Dictionary = {}
var hit_radius := 9.0


func configure(next_damage: float, next_velocity: Vector2, next_source_enemy: Enemy, next_radius := 9.0, next_lifetime := 1.4) -> void:
	damage = maxf(0.0, next_damage)
	movement_velocity = next_velocity
	source_enemy = next_source_enemy
	hit_radius = maxf(4.0, next_radius)
	lifetime_seconds = maxf(0.08, next_lifetime)
	monitoring = true
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_target_entered)
	area_entered.connect(_on_target_entered)
	var collision := CollisionShape2D.new()
	collision.name = "CollisionShape2D"
	var circle := CircleShape2D.new()
	circle.radius = hit_radius
	collision.shape = circle
	add_child(collision)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	global_position += movement_velocity * delta
	if _elapsed >= lifetime_seconds:
		queue_free()


func _on_target_entered(target: Node) -> void:
	var combat_target := _resolve_combat_target(target)
	if combat_target == null or combat_target == source_enemy or _hit_targets.has(combat_target):
		return
	_hit_targets[combat_target] = true
	combat_target.call("take_damage", damage, source_enemy)
	queue_free()


func _resolve_combat_target(collision_node: Node) -> Node:
	var candidate := collision_node
	while candidate != null:
		if candidate.has_method("take_damage"):
			return candidate
		candidate = candidate.get_parent()
	return null
