class_name PlayerCombatEffect
extends Area2D

enum Kind { MELEE_HITBOX, PROJECTILE }
enum EffectOrigin { BASIC_ATTACK, ACTIVE_SKILL }

var kind := Kind.MELEE_HITBOX
var damage := 0.0
var lifetime_seconds := 0.16
var movement_velocity := Vector2.ZERO
var restores_energy := false
var control_seconds := 0.0
var can_interrupt := false
var visual_style: StringName = &""
var effect_origin := EffectOrigin.BASIC_ATTACK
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
	next_can_interrupt := false,
	next_visual_style: StringName = &"",
	next_effect_origin := EffectOrigin.BASIC_ATTACK
) -> void:
	kind = next_kind
	damage = next_damage
	lifetime_seconds = next_lifetime_seconds
	movement_velocity = next_movement_velocity
	restores_energy = next_restores_energy
	source_player = next_source_player
	control_seconds = maxf(0.0, next_control_seconds)
	can_interrupt = next_can_interrupt
	visual_style = next_visual_style
	effect_origin = next_effect_origin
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
	queue_redraw()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if kind == Kind.PROJECTILE:
		global_position += movement_velocity * delta
	if _elapsed >= lifetime_seconds:
		queue_free()
	else:
		queue_redraw()


func _draw() -> void:
	var fade := clampf(1.0 - _elapsed / maxf(lifetime_seconds, 0.01), 0.0, 1.0)
	if kind == Kind.PROJECTILE:
		# Blue-purple seals communicate remote energy spending without text.
		draw_circle(Vector2.ZERO, 11.0, Color(0.12, 0.32, 0.78, 0.45 * fade))
		draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 16, Color(0.42, 0.78, 1.0, fade), 2.5, true)
		if visual_style == &"ranged_q":
			draw_line(Vector2(-20, 0), Vector2(18, 0), Color(0.77, 0.78, 0.94, fade), 4.0)
			draw_colored_polygon(PackedVector2Array([Vector2(18, 0), Vector2(8, -6), Vector2(8, 6)]), Color(0.34, 0.91, 0.95, fade))
		elif visual_style == &"ranged_e":
			draw_arc(Vector2.ZERO, 19.0, 0.0, TAU, 8, Color(0.34, 0.91, 0.95, fade), 3.0, true)
			draw_line(Vector2(-14, -14), Vector2(14, 14), Color(0.49, 0.24, 0.75, fade), 2.0)
			draw_line(Vector2(-14, 14), Vector2(14, -14), Color(0.49, 0.24, 0.75, fade), 2.0)
		elif visual_style == &"ranged_r":
			for angle in range(0, 360, 60):
				var ray := Vector2.RIGHT.rotated(deg_to_rad(angle))
				draw_line(ray * 5.0, ray * 22.0, Color(0.34, 0.91, 0.95, fade), 3.0)
			draw_circle(Vector2.ZERO, 5.0, Color(1.0, 0.42, 0.16, fade))
		else:
			draw_line(Vector2(-16, 0), Vector2(16, 0), Color(0.48, 0.3, 0.9, fade), 3.0)
		if control_seconds > 0.0:
			draw_arc(Vector2.ZERO, 18.0, 0.0, TAU, 20, Color(0.32, 0.95, 0.95, fade), 2.0, true)
	else:
		# Purple-silver crescents make the melee family readable at a glance.
		var combo_scale := 1.0
		if visual_style == &"melee_basic_2": combo_scale = 1.16
		elif visual_style == &"melee_basic_3" or visual_style == &"melee_r": combo_scale = 1.36
		draw_arc(Vector2.ZERO, 27.0 * combo_scale, -1.2, 1.2, 18, Color(0.77, 0.78, 0.94, fade), 5.0, true)
		draw_arc(Vector2.ZERO, 22.0 * combo_scale, -1.0, 1.0, 18, Color(0.49, 0.24, 0.75, fade), 4.0, true)
		if visual_style == &"melee_q":
			draw_line(Vector2(-28, 12), Vector2(34, -12), Color(0.48, 0.82, 0.96, fade), 3.0)
		elif visual_style == &"melee_e":
			draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 24, Color(0.32, 0.92, 0.91, fade), 3.0, true)
		elif visual_style == &"melee_r":
			draw_line(Vector2(-24, -20), Vector2(24, 20), Color(0.13, 0.06, 0.2, fade), 5.0)
			draw_line(Vector2(-24, 20), Vector2(24, -20), Color(0.77, 0.78, 0.94, fade), 3.0)
		if control_seconds > 0.0:
			draw_arc(Vector2.ZERO, 31.0, 0.0, TAU, 24, Color(0.32, 0.92, 0.91, fade), 2.0, true)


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
		var control_succeeded: Variant = combat_target.call("apply_control", control_seconds)
		if control_succeeded == true and source_player != null:
			source_player.on_control_confirmed()
	if can_interrupt and combat_target.has_method("interrupt_action"):
		combat_target.call("interrupt_action")
	if restores_energy and source_player != null:
		source_player.on_melee_hit(combat_target)
	if kind == Kind.PROJECTILE and effect_origin == EffectOrigin.ACTIVE_SKILL and source_player != null:
		source_player.on_ranged_skill_effective_hit()
	if kind == Kind.PROJECTILE:
		queue_free()


func _resolve_combat_target(collision_node: Node) -> Node:
	var candidate: Node = collision_node
	while candidate != null:
		if candidate.has_method("take_damage") or candidate.has_method("apply_control") or candidate.has_method("interrupt_action"):
			return candidate
		candidate = candidate.get_parent()
	return null
