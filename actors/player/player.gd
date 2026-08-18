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
signal health_changed(health: float, max_health: float)
signal defeated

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
var _level_attack_bonus := 0.0
var _base_max_health := 100.0
var _guard_until := 0.0
var _ranged_guard_until := 0.0
var _control_duration_bonus := 0.0
var _progression_energy_cap_bonus := 0
var _progression_energy_recovery_bonus := 0
var _progression_dodge_bonus := 0.0
var _progression_heal_bonus := 0.0
var _extra_energy_proc_ready_at := 0.0
var _health_initialized := false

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
		game_state.save_changed.connect(_on_game_save_changed.bind(game_state))
		apply_equipment_stats(game_state.equipment_stats)
		if game_state.save != null:
			apply_progression(game_state.save, true)
	health_changed.emit(health, max_health)


func _on_game_save_changed(initialize_health: bool, game_state: Node) -> void:
	if game_state.get("save") != null:
		apply_progression(game_state.get("save"), initialize_health)


func apply_equipment_stats(stats: Dictionary[StringName, float]) -> void:
	if _base_move_speed == 0.0:
		_base_move_speed = move_speed
	if _base_basic_attack_damage == 0.0:
		_base_basic_attack_damage = basic_attack_damage
	equipment_stats = stats.duplicate()
	move_speed = _base_move_speed + equipment_stats.get(&"move_speed", 0.0)
	basic_attack_damage = _base_basic_attack_damage + _level_attack_bonus + equipment_stats.get(&"attack", 0.0)
	dodge_duration = 0.22 + _progression_dodge_bonus + equipment_stats.get(&"dodge_invulnerability", 0.0)
	combat_state.energy_cap = 9 + _progression_energy_cap_bonus + int(equipment_stats.get(&"energy_capacity", 0.0))
	combat_state.energy = mini(combat_state.energy, combat_state.energy_cap)


func apply_progression(save: GameSave, initialize_health := false) -> void:
	if save == null:
		return
	_level_attack_bonus = maxf(0.0, float(save.level - 1) * 2.0)
	max_health = _base_max_health + maxf(0.0, float(save.level - 1) * 12.0)
	if initialize_health or not _health_initialized:
		health = max_health
		_health_initialized = true
	else:
		health = clampf(health, 0.0, max_health)
	_progression_energy_cap_bonus = 2 if save.seals.has(&"energy_capacity") else 0
	_progression_dodge_bonus = 0.05 if save.seals.has(&"dodge_invulnerability") else 0.0
	_control_duration_bonus = 0.25 if save.seals.has(&"control_duration") else 0.0
	_progression_energy_recovery_bonus = 1 if save.seals.has(&"melee_energy_gain") else 0
	_progression_heal_bonus = 0.2 if save.seals.has(&"potion_heal_speed") else 0.0
	apply_equipment_stats(equipment_stats)
	health_changed.emit(health, max_health)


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
	combat_state.gain_energy(1 + _progression_energy_recovery_bonus + int(equipment_stats.get(&"energy_recovery", 0.0)))
	var now := _now_seconds()
	if now >= _extra_energy_proc_ready_at and randf() < equipment_stats.get(&"extra_energy_proc_chance", 0.0):
		combat_state.gain_energy(1)
		_extra_energy_proc_ready_at = now + 0.5
	if _recovery_sfx != null:
		_recovery_sfx.play()


func on_control_confirmed() -> void:
	if _control_sfx != null:
		_control_sfx.play()
	control_confirmed.emit()


func take_damage(amount: float, _source: Node = null) -> float:
	if is_defeated or invulnerable:
		return 0.0
	if is_guarding():
		_guard_until = 0.0
		if _source != null and _source.has_method("take_damage"):
			_source.call("take_damage", attack_damage_for_form(false, 1.0) * 1.2, self)
		return 0.0
	var applied := preview_incoming_damage(amount)
	if applied <= 0.0:
		return 0.0
	health = maxf(0.0, health - applied)
	damage_received.emit(applied)
	health_changed.emit(health, max_health)
	if _hit_sfx != null:
		_hit_sfx.play()
	if health <= 0.0:
		is_defeated = true
		velocity = Vector2.ZERO
		_play_visual_clip(&"death", 0.8)
		defeated.emit()
	else:
		_play_visual_clip(&"hit", 0.2)
	return applied


func preview_incoming_damage(amount: float) -> float:
	var reduction := clampf(equipment_stats.get(&"damage_reduction", 0.0), 0.0, 0.8)
	if combat_state.form == AbilityData.Form.MELEE:
		reduction = 1.0 - (1.0 - reduction) * 0.88
		reduction = 1.0 - (1.0 - reduction) * (1.0 - clampf(equipment_stats.get(&"melee_damage_reduction", 0.0), 0.0, 0.8))
	if _now_seconds() < _ranged_guard_until:
		reduction = maxf(reduction, 0.25)
	var defense := maxf(0.0, equipment_stats.get(&"defense", 0.0))
	return maxf(0.0, amount * (1.0 - reduction) * (100.0 / (100.0 + defense)))


func attack_damage_for_form(ranged: bool, critical_roll := 1.0) -> float:
	var damage := basic_attack_damage
	if ranged:
		damage = damage * 1.25 + equipment_stats.get(&"ranged_attack", 0.0)
	else:
		damage += equipment_stats.get(&"melee_attack", 0.0)
	var critical_chance := clampf(equipment_stats.get(&"critical_chance", 0.0), 0.0, 1.0)
	if critical_roll < critical_chance:
		damage *= maxf(1.0, equipment_stats.get(&"critical_multiplier", 1.5))
	return damage


func control_duration_for(base_duration: float) -> float:
	return maxf(0.0, base_duration) * (1.0 + equipment_stats.get(&"control_duration", 0.0) + _control_duration_bonus)


func perform_gale_dash() -> void:
	velocity.x = _facing * maxf(dodge_speed, move_speed * 1.8)


func begin_guard() -> void:
	_guard_until = _now_seconds() + 0.55


func is_guarding() -> bool:
	return combat_state.form == AbilityData.Form.MELEE and _now_seconds() < _guard_until


func on_ranged_skill_effective_hit() -> void:
	if equipment_stats.get(&"ranged_hit_damage_reduction", 0.0) > 0.0:
		_ranged_guard_until = _now_seconds() + equipment_stats.get(&"ranged_hit_damage_reduction_duration", 3.0)


func recover_health(amount: float) -> float:
	var scaled: float = maxf(0.0, amount) * (1.0 + _progression_heal_bonus + equipment_stats.get(&"potion_heal_speed", 0.0))
	var before: float = health
	health = minf(max_health, health + scaled)
	health_changed.emit(health, max_health)
	return health - before


func respawn_at(checkpoint_position: Vector2) -> void:
	global_position = checkpoint_position if is_inside_tree() else checkpoint_position
	health = max_health
	is_defeated = false
	invulnerable = false
	_guard_until = 0.0
	_ranged_guard_until = 0.0
	_dodge_remaining = 0.0
	velocity = Vector2.ZERO
	current_attack_animation = &""
	_melee_hit_targets.clear()
	combat_state.energy = combat_state.energy_cap
	health_changed.emit(health, max_health)


func _abilities_for_current_form() -> Array[AbilityData]:
	var result: Array[AbilityData] = []
	for ability in abilities:
		if ability.form == combat_state.form:
			result.append(ability)
	return result


func _spawn_skill_effect(ability: AbilityData) -> void:
	if ability.form == AbilityData.Form.MELEE and ability.id == &"回风斩":
		perform_gale_dash()
	if ability.form == AbilityData.Form.MELEE and ability.id == &"镇势":
		begin_guard()
		return
	var damage := attack_damage_for_form(ability.form == AbilityData.Form.RANGED, randf()) * ability.damage_multiplier
	var applied_control := control_duration_for(ability.control_seconds)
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
			applied_control,
			ability.can_interrupt,
			_animation_name_for_ability(ability),
			PlayerCombatEffectScript.EffectOrigin.ACTIVE_SKILL
		)
		add_child(projectile)
	else:
		_spawn_melee_hitbox(
			"%sHitbox" % ability.id,
			damage,
			true,
			applied_control,
			ability.can_interrupt,
			_animation_name_for_ability(ability),
			PlayerCombatEffectScript.EffectOrigin.ACTIVE_SKILL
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
	visual_style: StringName = &"melee_basic_1",
	effect_origin := PlayerCombatEffectScript.EffectOrigin.BASIC_ATTACK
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
		visual_style,
		effect_origin
	)
	add_child(hitbox)


func _spawn_ranged_basic_effect() -> void:
	var projectile := PlayerCombatEffectScript.new()
	projectile.name = "RangedBasicProjectile"
	projectile.position = Vector2(_facing * 28.0, -8.0)
	projectile.configure(
		PlayerCombatEffectScript.Kind.PROJECTILE,
		attack_damage_for_form(true, randf()),
		0.65,
		Vector2(_facing * 560.0, 0.0),
		false,
		self,
		0.0,
		false,
		&"ranged_basic_attack",
		PlayerCombatEffectScript.EffectOrigin.BASIC_ATTACK
	)
	add_child(projectile)


func _on_form_changed(form: AbilityData.Form) -> void:
	form_switched.emit(form)


func _now_seconds() -> float:
	return Time.get_ticks_msec() / 1000.0
