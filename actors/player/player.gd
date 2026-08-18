class_name Player
extends CharacterBody2D

const AbilityDataScript = preload("res://domain/ability_data.gd")
const PlayerCombatStateScript = preload("res://domain/player_combat_state.gd")

signal form_switched(form: AbilityData.Form)
signal ability_cast(ability: AbilityData)
signal basic_attack_started(animation_name: StringName)

@export var move_speed := 280.0
@export var jump_velocity := -460.0
@export var dodge_speed := 560.0
@export var dodge_duration := 0.22
@export var abilities: Array[AbilityData] = []

var combat_state: PlayerCombatState = PlayerCombatStateScript.new()
var invulnerable := false
var current_attack_animation: StringName = &""
var _dodge_remaining := 0.0
var _facing := 1.0
var _melee_hit_targets: Dictionary = {}

@onready var _animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer")


func _ready() -> void:
	combat_state.form_changed.connect(_on_form_changed)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	if _dodge_remaining > 0.0:
		_dodge_remaining = maxf(0.0, _dodge_remaining - delta)
		invulnerable = _dodge_remaining > 0.0
		velocity.x = _facing * dodge_speed
	else:
		invulnerable = false
		var direction := Input.get_axis("move_left", "move_right")
		velocity.x = move_toward(velocity.x, direction * move_speed, move_speed * 12.0 * delta)
		if direction != 0.0:
			_facing = signf(direction)
		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity
		if Input.is_action_just_pressed("dodge"):
			_start_dodge()
	move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("switch_form"):
		combat_state.switch_form()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("attack"):
		_start_basic_attack()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("skill_q"):
		_cast_skill(0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("skill_e"):
		_cast_skill(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("skill_r"):
		_cast_skill(2)
		get_viewport().set_input_as_handled()


func _start_dodge() -> void:
	_dodge_remaining = dodge_duration
	invulnerable = true


func _start_basic_attack() -> void:
	_melee_hit_targets.clear()
	current_attack_animation = &"ranged_basic_attack" if combat_state.form == AbilityData.Form.RANGED else &"melee_basic_attack"
	if _animation_player != null and _animation_player.has_animation(current_attack_animation):
		_animation_player.play(current_attack_animation)
	basic_attack_started.emit(current_attack_animation)


func _cast_skill(slot: int) -> void:
	var form_abilities := _abilities_for_current_form()
	if slot >= form_abilities.size():
		return
	var ability := form_abilities[slot]
	if not combat_state.try_cast(ability, _now_seconds()):
		return
	_spawn_skill_effect(ability)
	ability_cast.emit(ability)


func on_melee_hit(target: Object) -> void:
	if combat_state.form != AbilityData.Form.MELEE or target == null or _melee_hit_targets.has(target):
		return
	_melee_hit_targets[target] = true
	combat_state.on_melee_effective_hit(_now_seconds())


func _abilities_for_current_form() -> Array[AbilityData]:
	var result: Array[AbilityData] = []
	for ability in abilities:
		if ability.form == combat_state.form:
			result.append(ability)
	return result


func _spawn_skill_effect(ability: AbilityData) -> void:
	var effect := Area2D.new()
	effect.name = "%sEffect" % ability.id
	effect.set_meta("ability_id", ability.id)
	effect.set_meta("is_projectile", ability.form == AbilityData.Form.RANGED)
	add_child(effect)


func _on_form_changed(form: AbilityData.Form) -> void:
	form_switched.emit(form)


func _now_seconds() -> float:
	return Time.get_ticks_msec() / 1000.0
