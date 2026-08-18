class_name Enemy
extends CharacterBody2D

const CombatResolverScript = preload("res://systems/combat_resolver.gd")
const EnemyProjectileScript = preload("res://actors/enemies/enemy_projectile.gd")
const EnemyTelegraphScript = preload("res://actors/enemies/enemy_telegraph.gd")

signal died(enemy_id: StringName, is_boss: bool)
signal action_telegraphed(action_name: StringName, color: Color)
signal control_applied(duration_seconds: float)

enum Archetype { WANDERING_SOUL, PAPER_PUPPET, LAMP_WISP, RIFT_CONTRACT_ATTENDANT }
enum AiState { IDLE, CHASING, TELEGRAPHING, ATTACKING, CONTROLLED, DEAD }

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


func _ready() -> void:
	health = clampf(health, 0.0, max_health)
	_ensure_hurtbox()
	action_telegraphed.connect(_show_telegraph)


func _physics_process(_delta: float) -> void:
	if is_defeated:
		return
	var now := _now_seconds()
	if now < controlled_until:
		ai_state = AiState.CONTROLLED
		velocity = Vector2.ZERO
		return
	if target != null and is_instance_valid(target):
		_run_archetype_ai(now)
	else:
		ai_state = AiState.IDLE
		velocity = Vector2.ZERO
	move_and_slide()


## Compatible with PlayerCombatEffect: targets need only expose this method.
func take_damage(amount: float, _source: Node = null) -> void:
	if is_defeated or _now_seconds() < shielded_until:
		return
	var result := CombatResolverScript.resolve(
		{"damage": amount},
		{"health": health, "defense": defense},
		_now_seconds()
	)
	var applied := result.damage
	health = maxf(0.0, health - applied)
	if health <= 0.0:
		is_defeated = true
		ai_state = AiState.DEAD
		died.emit(enemy_id, is_boss)


func apply_control(duration_seconds: float) -> void:
	if is_defeated:
		return
	controlled_until = maxf(controlled_until, _now_seconds() + maxf(0.0, duration_seconds))
	control_applied.emit(maxf(0.0, duration_seconds))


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
		velocity = offset.normalized() * move_speed
		return
	velocity = Vector2.ZERO
	if now >= attack_ready_at:
		ai_state = AiState.TELEGRAPHING
		var action := &"heavy_paper_strike" if archetype == Archetype.PAPER_PUPPET else &"soul_claw"
		action_telegraphed.emit(action, Color("6c8ee8"))
		interruptible_until = now + 0.45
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


func _show_telegraph(action_name: StringName, color: Color) -> void:
	var telegraph := EnemyTelegraphScript.new()
	telegraph.name = "Telegraph_%s" % action_name
	telegraph.show_telegraph(action_name, color)
	add_child(telegraph)


func _now_seconds() -> float:
	return Time.get_ticks_msec() / 1000.0
