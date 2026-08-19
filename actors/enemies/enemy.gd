class_name Enemy
extends CharacterBody2D

const CombatResolverScript = preload("res://systems/combat_resolver.gd")
const EnemyProjectileScript = preload("res://actors/enemies/enemy_projectile.gd")
const EnemyTelegraphScript = preload("res://actors/enemies/enemy_telegraph.gd")

signal died(enemy_id: StringName, is_boss: bool)
signal action_telegraphed(action_name: StringName, color: Color)
signal control_applied(duration_seconds: float)
signal damage_received(amount: float)

enum Archetype { WANDERING_SOUL, PAPER_PUPPET, LAMP_WISP, RIFT_CONTRACT_ATTENDANT }
enum AiState { IDLE, CHASING, TELEGRAPHING, ATTACKING, CONTROLLED, HIT, DEAD }

@export var enemy_id: StringName = &"wandering_soul"
@export var archetype := Archetype.WANDERING_SOUL
@export var max_health := 40.0
@export var health := 40.0
@export var defense := 0.0
@export var move_speed := 90.0
@export var attack_damage := 8.0
@export var is_boss := false

var ai_state := AiState.IDLE
var is_defeated := false
var controlled_until := 0.0
var shielded_until := 0.0
var attack_ready_at := 0.0
var interruptible_until := 0.0
var target: Node2D
var _base_visual_region := Rect2()
var _hit_visual_until := 0.0
var last_rendered_state := AiState.IDLE

@onready var _visual: Sprite2D = get_node_or_null("Visual")
@onready var _animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer")
@onready var _hit_sfx: AudioStreamPlayer2D = get_node_or_null("HitSfx")


func _ready() -> void:
	health = clampf(health, 0.0, max_health)
	_ensure_hurtbox()
	action_telegraphed.connect(_show_telegraph)
	if _visual != null:
		_base_visual_region = _visual.region_rect


func _physics_process(_delta: float) -> void:
	if is_defeated:
		ai_state = AiState.DEAD
		velocity = Vector2.ZERO
		_update_visual()
		return
	var now := _now_seconds()
	if now < controlled_until:
		ai_state = AiState.CONTROLLED
		velocity = Vector2.ZERO
		_update_visual()
		return
	if target != null and is_instance_valid(target):
		_run_archetype_ai(now)
	else:
		ai_state = AiState.IDLE
		velocity = Vector2.ZERO
	move_and_slide()
	_update_visual()


## Compatible with PlayerCombatEffect: targets need only expose this method.
func take_damage(amount: float, _source: Node = null) -> float:
	if is_defeated or _now_seconds() < shielded_until:
		return 0.0
	var result := CombatResolverScript.resolve(
		{"damage": amount},
		{"health": health, "defense": defense},
		_now_seconds()
	)
	var applied := result.damage
	if applied <= 0.0:
		return 0.0
	health = maxf(0.0, health - applied)
	damage_received.emit(applied)
	_hit_visual_until = _now_seconds() + 0.2
	_play_animation(&"hit")
	if _hit_sfx != null:
		_hit_sfx.play()
	if _visual != null:
		var tween := create_tween()
		_visual.modulate = Color("ff8a62")
		tween.tween_property(_visual, "modulate", Color.WHITE, 0.18)
	if health <= 0.0:
		is_defeated = true
		ai_state = AiState.DEAD
		_play_animation(&"death")
		if _visual != null:
			create_tween().tween_property(_visual, "modulate:a", 0.0, 0.55)
		died.emit(enemy_id, is_boss)
	_update_visual()
	return applied


func apply_control(duration_seconds: float) -> bool:
	var applied_duration := maxf(0.0, duration_seconds)
	if is_defeated or applied_duration <= 0.0:
		return false
	controlled_until = maxf(controlled_until, _now_seconds() + applied_duration)
	ai_state = AiState.CONTROLLED
	if _visual != null:
		_visual.modulate = Color("55e6ef")
		create_tween().tween_property(_visual, "modulate", Color.WHITE, maxf(0.15, applied_duration))
	_update_visual()
	control_applied.emit(applied_duration)
	return true


func interrupt_action() -> void:
	if is_defeated or _now_seconds() >= interruptible_until:
		return
	attack_ready_at = _now_seconds() + 0.5
	interruptible_until = 0.0
	ai_state = AiState.IDLE


func set_target(next_target: Node2D) -> void:
	target = next_target


func _run_archetype_ai(now: float) -> void:
	var offset := target.global_position - global_position
	var distance := offset.length()
	if archetype == Archetype.LAMP_WISP:
		_run_lamp_wisp(now, offset, distance)
	elif archetype == Archetype.RIFT_CONTRACT_ATTENDANT:
		_run_attendant(now, offset, distance)
	else:
		_run_melee_enemy(now, offset, distance)


func _run_melee_enemy(now: float, offset: Vector2, distance: float) -> void:
	if distance > 52.0:
		ai_state = AiState.CHASING
		_play_animation(&"move")
		velocity = offset.normalized() * move_speed
		return
	velocity = Vector2.ZERO
	if now >= attack_ready_at:
		ai_state = AiState.TELEGRAPHING
		_play_animation(&"attack")
		var action := &"heavy_paper_strike" if archetype == Archetype.PAPER_PUPPET else &"soul_claw"
		action_telegraphed.emit(action, Color("6c8ee8"))
		interruptible_until = now + 0.45
		_spawn_contact_attack(offset)
		attack_ready_at = now + (1.15 if archetype == Archetype.PAPER_PUPPET else 0.8)


func _run_lamp_wisp(now: float, offset: Vector2, distance: float) -> void:
	if distance < 150.0:
		ai_state = AiState.CHASING
		velocity = -offset.normalized() * move_speed * 0.55
	elif distance > 260.0:
		ai_state = AiState.CHASING
		velocity = offset.normalized() * move_speed * 0.55
	else:
		velocity = Vector2.ZERO
		if now >= attack_ready_at:
			ai_state = AiState.TELEGRAPHING
			_play_animation(&"attack")
			action_telegraphed.emit(&"slow_lamp_projectile", Color("7da4ff"))
			interruptible_until = now + 0.35
			_spawn_lamp_projectile(offset)
			attack_ready_at = now + 1.4


func _run_attendant(now: float, offset: Vector2, distance: float) -> void:
	if now >= shielded_until and now >= attack_ready_at:
		shielded_until = now + 0.55
		attack_ready_at = now + 2.0
		action_telegraphed.emit(&"contract_shield", Color("7d58b5"))
	_run_melee_enemy(now, offset, distance)


func _ensure_hurtbox() -> void:
	if get_node_or_null("Hurtbox") != null:
		return
	var hurtbox := Area2D.new()
	hurtbox.name = "Hurtbox"
	hurtbox.collision_layer = 1
	hurtbox.collision_mask = 0
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 18.0
	shape.shape = circle
	hurtbox.add_child(shape)
	add_child(hurtbox)


func _spawn_lamp_projectile(offset: Vector2) -> void:
	var projectile := EnemyProjectileScript.new()
	projectile.name = "LampWispProjectile"
	projectile.position = offset.normalized() * 20.0
	projectile.configure(attack_damage, offset.normalized() * 165.0, self)
	add_child(projectile)


func _spawn_contact_attack(offset: Vector2) -> void:
	var attack := EnemyProjectileScript.new()
	attack.name = "EnemyMeleeAttack"
	attack.position = offset.normalized() * 28.0
	attack.configure(attack_damage, Vector2.ZERO, self, 28.0, 0.22)
	add_child(attack)


func resolve_attack(player_target: Node) -> float:
	if player_target == null or not player_target.has_method("take_damage"):
		return 0.0
	return float(player_target.call("take_damage", attack_damage, self))


func _show_telegraph(action_name: StringName, color: Color) -> void:
	var telegraph := EnemyTelegraphScript.new()
	telegraph.name = "Telegraph_%s" % action_name
	telegraph.show_telegraph(action_name, color)
	add_child(telegraph)


func _play_animation(animation_name: StringName) -> void:
	if _animation_player != null and _animation_player.has_animation(animation_name):
		if _animation_player.current_animation != animation_name:
			_animation_player.play(animation_name)


func _update_visual() -> void:
	var visual_state := AiState.HIT if _now_seconds() < _hit_visual_until and ai_state != AiState.DEAD else ai_state
	last_rendered_state = visual_state
	if _visual == null or _base_visual_region.size == Vector2.ZERO:
		return
	if target != null and is_instance_valid(target):
		_visual.flip_h = target.global_position.x < global_position.x
	_visual.region_rect = visual_region_for_state(visual_state)


func visual_region_for_state(state: AiState) -> Rect2:
	var frame := 0
	if state == AiState.ATTACKING or state == AiState.TELEGRAPHING:
		frame = 1
	elif state == AiState.CONTROLLED or state == AiState.HIT:
		frame = 2
	elif state == AiState.DEAD:
		frame = 3
	var region := _base_visual_region
	region.position.x += _base_visual_region.size.x * frame
	return region


func _now_seconds() -> float:
	return Time.get_ticks_msec() / 1000.0
