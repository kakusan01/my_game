class_name Player
extends CharacterBody2D

const AbilityDataScript = preload("res://domain/ability_data.gd")
const PlayerCombatStateScript = preload("res://domain/player_combat_state.gd")
const PlayerCombatEffectScript = preload("res://actors/player/combat_effect.gd")

signal form_switched(form: AbilityData.Form)
signal ability_cast(ability: AbilityData)
signal basic_attack_started(animation_name: StringName)
signal control_confirmed
signal damage_received(amount: float)

@export var move_speed := 280.0
@export var jump_velocity := -460.0
@export var dodge_speed := 560.0
@export var dodge_duration := 0.22
@export var basic_attack_damage := 10.0
@export var max_health := 100.0
@export var health := 100.0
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
var _action_visual_started := 0.0
var _action_visual_clip: StringName = &""
var _melee_combo_step := 0
var _melee_combo_expires_at := 0.0
var is_defeated := false

@onready var _animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer")
@onready var _visual: Sprite2D = get_node_or_null("Visual")
@onready var _recovery_sfx: AudioStreamPlayer2D = get_node_or_null("RecoverySfx")
@onready var _remote_sfx: AudioStreamPlayer2D = get_node_or_null("RemoteSpendSfx")
@onready var _cast_sfx: AudioStreamPlayer2D = get_node_or_null("CastSfx")
@onready var _control_sfx: AudioStreamPlayer2D = get_node_or_null("ControlSfx")
@onready var _dodge_sfx: AudioStreamPlayer2D = get_node_or_null("DodgeSfx")
@onready var _hit_sfx: AudioStreamPlayer2D = get_node_or_null("HitSfx")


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
	if is_defeated:
		velocity = Vector2.ZERO
		_update_visual()
		return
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
	_play_visual_clip(&"dodge", dodge_duration)


func _start_basic_attack() -> void:
	_melee_hit_targets.clear()
	var now := _now_seconds()
	if combat_state.form == AbilityData.Form.MELEE:
		_melee_combo_step = (_melee_combo_step % 3) + 1 if now <= _melee_combo_expires_at else 1
		_melee_combo_expires_at = now + 0.72
		current_attack_animation = StringName("melee_basic_%d" % _melee_combo_step)
	else:
		current_attack_animation = &"ranged_basic_attack"
	if combat_state.form == AbilityData.Form.MELEE:
		var combo_multiplier: float = [1.0, 1.1, 1.3][_melee_combo_step - 1]
		_spawn_melee_hitbox("MeleeBasicSwing", basic_attack_damage * combo_multiplier, true, 0.0, false, current_attack_animation)
	else:
		_spawn_ranged_basic_effect()
	_play_visual_clip(current_attack_animation, [0.22, 0.27, 0.34][_melee_combo_step - 1] if combat_state.form == AbilityData.Form.MELEE else 0.3)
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


func on_control_confirmed() -> void:
	if _control_sfx != null:
		_control_sfx.play()
	control_confirmed.emit()


func take_damage(amount: float, _source: Node = null) -> float:
	if is_defeated or invulnerable:
		return 0.0
	var applied := maxf(0.0, amount)
	if applied <= 0.0:
		return 0.0
	health = maxf(0.0, health - applied)
	damage_received.emit(applied)
	if _hit_sfx != null:
		_hit_sfx.play()
	if health <= 0.0:
		is_defeated = true
		_play_visual_clip(&"death", 0.8)
	else:
		_play_visual_clip(&"hit", 0.2)
	return applied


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
			ability.can_interrupt,
			_animation_name_for_ability(ability)
		)
		add_child(projectile)
	else:
		_spawn_melee_hitbox(
			"%sHitbox" % ability.id,
			damage,
			true,
			ability.control_seconds,
			ability.can_interrupt,
			_animation_name_for_ability(ability)
		)


func _play_ability_feedback(ability: AbilityData) -> void:
	var animation_name := _animation_name_for_ability(ability)
	var duration: float = {&"melee_q": 0.34, &"melee_e": 0.42, &"melee_r": 0.5, &"ranged_q": 0.32, &"ranged_e": 0.44, &"ranged_r": 0.56}.get(animation_name, 0.36)
	_play_visual_clip(animation_name, duration)
	if ability.form == AbilityData.Form.RANGED and _remote_sfx != null:
		_remote_sfx.play()
	elif _cast_sfx != null:
		_cast_sfx.play()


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
	var now := _now_seconds()
	var clip := _action_visual_clip if now < _attack_visual_until else &""
	var elapsed := now - _action_visual_started if clip != &"" else now
	if clip == &"":
		_action_visual_clip = &""
		if is_defeated:
			clip = &"death"
		elif _dodge_remaining > 0.0:
			clip = &"dodge"
		elif not is_on_floor():
			clip = &"jump"
		elif absf(velocity.x) > 10.0:
			clip = &"run"
		else:
			clip = &"idle"
	var data := _clip_data(clip)
	var frame_count := int(data[&"frames"])
	var frame := mini(int(elapsed * float(data[&"fps"])), frame_count - 1)
	if bool(data[&"loop"]):
		frame %= frame_count
	_visual.region_rect = visual_region_for_clip(clip, frame)


func _play_visual_clip(clip: StringName, duration: float) -> void:
	_action_visual_clip = clip
	_action_visual_started = _now_seconds()
	_attack_visual_until = _action_visual_started + duration
	if _animation_player != null and _animation_player.has_animation(clip):
		_animation_player.play(clip)


func visual_region_for_clip(clip: StringName, frame: int) -> Rect2:
	var data := _clip_data(clip)
	var origin: Vector2 = data[&"origin"]
	var cell: Vector2 = data[&"cell"]
	return Rect2(origin + Vector2(cell.x * clampi(frame, 0, int(data[&"frames"]) - 1), 0.0), cell)


func _clip_data(clip: StringName) -> Dictionary:
	match clip:
		&"run": return {&"origin": Vector2(0, 105), &"cell": Vector2(100, 110), &"frames": 6, &"fps": 10.0, &"loop": true}
		&"jump": return {&"origin": Vector2(0, 210), &"cell": Vector2(100, 110), &"frames": 2, &"fps": 5.0, &"loop": false}
		&"dodge": return {&"origin": Vector2(0, 315), &"cell": Vector2(100, 110), &"frames": 4, &"fps": 15.0, &"loop": false}
		&"hit": return {&"origin": Vector2(0, 420), &"cell": Vector2(100, 110), &"frames": 2, &"fps": 10.0, &"loop": false}
		&"death": return {&"origin": Vector2(200, 420), &"cell": Vector2(100, 110), &"frames": 4, &"fps": 5.0, &"loop": false}
		&"melee_basic_1": return {&"origin": Vector2(0, 530), &"cell": Vector2(100, 110), &"frames": 3, &"fps": 13.0, &"loop": false}
		&"melee_basic_2": return {&"origin": Vector2(300, 530), &"cell": Vector2(100, 110), &"frames": 3, &"fps": 11.0, &"loop": false}
		&"melee_basic_3": return {&"origin": Vector2(600, 530), &"cell": Vector2(100, 110), &"frames": 4, &"fps": 12.0, &"loop": false}
		&"melee_q": return {&"origin": Vector2(0, 640), &"cell": Vector2(100, 110), &"frames": 4, &"fps": 12.0, &"loop": false}
		&"melee_e": return {&"origin": Vector2(400, 640), &"cell": Vector2(100, 110), &"frames": 4, &"fps": 9.0, &"loop": false}
		&"melee_r": return {&"origin": Vector2(800, 640), &"cell": Vector2(100, 110), &"frames": 4, &"fps": 8.0, &"loop": false}
		&"ranged_basic_attack": return {&"origin": Vector2(0, 750), &"cell": Vector2(100, 110), &"frames": 3, &"fps": 10.0, &"loop": false}
		&"ranged_q": return {&"origin": Vector2(0, 850), &"cell": Vector2(100, 110), &"frames": 4, &"fps": 12.0, &"loop": false}
		&"ranged_e": return {&"origin": Vector2(400, 960), &"cell": Vector2(100, 110), &"frames": 4, &"fps": 9.0, &"loop": false}
		&"ranged_r": return {&"origin": Vector2(800, 1070), &"cell": Vector2(100, 110), &"frames": 4, &"fps": 7.0, &"loop": false}
		_: return {&"origin": Vector2(0, 0), &"cell": Vector2(100, 110), &"frames": 4, &"fps": 4.0, &"loop": true}


func _spawn_melee_hitbox(
	effect_name: String,
	damage: float,
	restores_energy: bool,
	control_seconds := 0.0,
	can_interrupt := false,
	visual_style: StringName = &"melee_basic_1"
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
		can_interrupt,
		visual_style
	)
	add_child(hitbox)


func _spawn_ranged_basic_effect() -> void:
	var projectile := PlayerCombatEffectScript.new()
	projectile.name = "RangedBasicProjectile"
	projectile.position = Vector2(_facing * 28.0, -8.0)
	projectile.configure(
		PlayerCombatEffectScript.Kind.PROJECTILE,
		basic_attack_damage * 0.8,
		0.65,
		Vector2(_facing * 560.0, 0.0),
		false,
		self,
		0.0,
		false,
		&"ranged_basic_attack"
	)
	add_child(projectile)


func _on_form_changed(form: AbilityData.Form) -> void:
	form_switched.emit(form)


func _now_seconds() -> float:
	return Time.get_ticks_msec() / 1000.0
