class_name Player
extends CharacterBody2D

const AbilityDataScript = preload("res://domain/ability_data.gd")
const PlayerCombatStateScript = preload("res://domain/player_combat_state.gd")
const PlayerCombatEffectScript = preload("res://actors/player/combat_effect.gd")

signal form_switched(form: AbilityData.Form)
signal ability_cast(ability: AbilityData)
signal basic_attack_started(animation_name: StringName)

@export var move_speed := 280.0
@export var jump_velocity := -460.0
@export var dodge_speed := 560.0
@export var dodge_duration := 0.22
@export var basic_attack_damage := 10.0
@export var abilities: Array[AbilityData] = []

var combat_state: PlayerCombatState = PlayerCombatStateScript.new()
var invulnerable := false
var current_attack_animation: StringName = &""
var _dodge_remaining := 0.0
var _facing := 1.0
var _melee_hit_targets: Dictionary = {}
var equipment_stats: Dictionary[StringName, float] = {}
var _base_move_speed := 0.0
var _base_basic_attack_damage := 0.0
var _attack_visual_until := 0.0
var _visual_row := 0
var _visual_frame := 0

@onready var _animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer")
@onready var _visual: Sprite2D = get_node_or_null("Visual")
@onready var _recovery_sfx: AudioStreamPlayer2D = get_node_or_null("RecoverySfx")
@onready var _remote_sfx: AudioStreamPlayer2D = get_node_or_null("RemoteSpendSfx")
@onready var _cast_sfx: AudioStreamPlayer2D = get_node_or_null("CastSfx")
@onready var _control_sfx: AudioStreamPlayer2D = get_node_or_null("ControlSfx")
@onready var _dodge_sfx: AudioStreamPlayer2D = get_node_or_null("DodgeSfx")


func _ready() -> void:
	combat_state.form_changed.connect(_on_form_changed)
	_base_move_speed = move_speed
	_base_basic_attack_damage = basic_attack_damage
	var game_state := get_node_or_null("/root/GameState") if is_inside_tree() else null
	if game_state != null:
		game_state.equipment_stats_changed.connect(apply_equipment_stats)
		apply_equipment_stats(game_state.equipment_stats)


func apply_equipment_stats(stats: Dictionary[StringName, float]) -> void:
	if _base_move_speed == 0.0:
		_base_move_speed = move_speed
	if _base_basic_attack_damage == 0.0:
		_base_basic_attack_damage = basic_attack_damage
	equipment_stats = stats.duplicate()
	move_speed = _base_move_speed + equipment_stats.get(&"move_speed", 0.0)
	basic_attack_damage = _base_basic_attack_damage + equipment_stats.get(&"attack", 0.0)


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
	_update_visual()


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
	if _dodge_sfx != null:
		_dodge_sfx.play()
	if _animation_player != null and _animation_player.has_animation(&"dodge"):
		_animation_player.play(&"dodge")


func _start_basic_attack() -> void:
	_melee_hit_targets.clear()
	current_attack_animation = &"ranged_basic_attack" if combat_state.form == AbilityData.Form.RANGED else &"melee_basic_attack"
	if combat_state.form == AbilityData.Form.MELEE:
		_spawn_melee_hitbox("MeleeBasicSwing", basic_attack_damage, true)
	if _animation_player != null and _animation_player.has_animation(current_attack_animation):
		_animation_player.play(current_attack_animation)
	_attack_visual_until = _now_seconds() + 0.28
	basic_attack_started.emit(current_attack_animation)


func _cast_skill(slot: int) -> void:
	var form_abilities := _abilities_for_current_form()
	if slot >= form_abilities.size():
		return
	var ability := form_abilities[slot]
	if not combat_state.try_cast(ability, _now_seconds()):
		return
	_spawn_skill_effect(ability)
	_play_ability_feedback(ability)
	ability_cast.emit(ability)


func on_melee_hit(target: Object) -> void:
	if combat_state.form != AbilityData.Form.MELEE or target == null or _melee_hit_targets.has(target):
		return
	_melee_hit_targets[target] = true
	combat_state.on_melee_effective_hit(_now_seconds())
	if _recovery_sfx != null:
		_recovery_sfx.play()


func _abilities_for_current_form() -> Array[AbilityData]:
	var result: Array[AbilityData] = []
	for ability in abilities:
		if ability.form == combat_state.form:
			result.append(ability)
	return result


func _spawn_skill_effect(ability: AbilityData) -> void:
	var damage := basic_attack_damage * ability.damage_multiplier
	if ability.form == AbilityData.Form.RANGED:
		var projectile := PlayerCombatEffectScript.new()
		projectile.name = "%sProjectile" % ability.id
		projectile.position = Vector2(_facing * 28.0, -8.0)
		projectile.configure(
			PlayerCombatEffectScript.Kind.PROJECTILE,
			damage,
			0.8,
			Vector2(_facing * 620.0, 0.0),
			false,
			self,
			ability.control_seconds,
			ability.can_interrupt
		)
		add_child(projectile)
	else:
		_spawn_melee_hitbox("%sHitbox" % ability.id, damage, true, ability.control_seconds, ability.can_interrupt)


func _play_ability_feedback(ability: AbilityData) -> void:
	var animation_name := _animation_name_for_ability(ability)
	if _animation_player != null and _animation_player.has_animation(animation_name):
		_animation_player.play(animation_name)
	_attack_visual_until = _now_seconds() + 0.36
	if ability.form == AbilityData.Form.RANGED and _remote_sfx != null:
		_remote_sfx.play()
	elif _cast_sfx != null:
		_cast_sfx.play()
	if ability.control_seconds > 0.0 and _control_sfx != null:
		_control_sfx.play()


func _animation_name_for_ability(ability: AbilityData) -> StringName:
	var prefix := "ranged" if ability.form == AbilityData.Form.RANGED else "melee"
	var slot := "q"
	if ability.id == &"镇势" or ability.id == &"缚灵符":
		slot = "e"
	elif ability.id == &"断契式" or ability.id == &"雷火印":
		slot = "r"
	return StringName("%s_%s" % [prefix, slot])


func _update_visual() -> void:
	if _visual == null:
		return
	_visual.flip_h = _facing < 0.0
	var row := 0
	var row_y := 0.0
	var frame_count := 4
	var speed := 4.0
	if _now_seconds() < _attack_visual_until:
		row = 5 if combat_state.form == AbilityData.Form.MELEE else 8
		row_y = 530.0 if combat_state.form == AbilityData.Form.MELEE else 850.0
		frame_count = 4
		speed = 12.0
	elif _dodge_remaining > 0.0:
		row = 3
		row_y = 315.0
		frame_count = 4
		speed = 15.0
	elif not is_on_floor():
		row = 2
		row_y = 210.0
		frame_count = 2
		speed = 5.0
	elif absf(velocity.x) > 10.0:
		row = 1
		row_y = 105.0
		frame_count = 6
		speed = 10.0
	var frame := int(_now_seconds() * speed) % frame_count
	if row != _visual_row or frame != _visual_frame:
		_visual_row = row
		_visual_frame = frame
		_visual.region_rect = Rect2(frame * 100.0, row_y, 100.0, 110.0)


func _spawn_melee_hitbox(
	effect_name: String,
	damage: float,
	restores_energy: bool,
	control_seconds := 0.0,
	can_interrupt := false
) -> void:
	var hitbox := PlayerCombatEffectScript.new()
	hitbox.name = effect_name
	hitbox.position = Vector2(_facing * 34.0, -4.0)
	hitbox.configure(
		PlayerCombatEffectScript.Kind.MELEE_HITBOX,
		damage,
		0.16,
		Vector2.ZERO,
		restores_energy,
		self,
		control_seconds,
		can_interrupt
	)
	add_child(hitbox)


func _on_form_changed(form: AbilityData.Form) -> void:
	form_switched.emit(form)


func _now_seconds() -> float:
	return Time.get_ticks_msec() / 1000.0
