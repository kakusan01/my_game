extends RefCounted

const AbilityDataScript = preload("res://domain/ability_data.gd")
const PlayerScript = preload("res://actors/player/player.gd")
const EnemyScript = preload("res://actors/enemies/enemy.gd")


class DamageTarget extends Node2D:
	var damage_taken := 0.0
	var hit_count := 0

	func take_damage(amount: float, _source: Node) -> void:
		damage_taken += amount
		hit_count += 1


class ControlTarget extends DamageTarget:
	var control_seconds := 0.0
	var interrupted := false

	func apply_control(duration_seconds: float) -> void:
		control_seconds = duration_seconds

	func interrupt_action() -> void:
		interrupted = true


func _hurtbox_for(owner: Node2D) -> Area2D:
	var hurtbox := Area2D.new()
	hurtbox.name = "Hurtbox"
	owner.add_child(hurtbox)
	return hurtbox


func run(t) -> void:
	var player := PlayerScript.new()
	player._ready()
	var combo_clips: Array[StringName] = []
	player.basic_attack_started.connect(func(clip: StringName) -> void: combo_clips.append(clip))
	var target := DamageTarget.new()
	player._start_basic_attack()
	var swing := player.get_node_or_null("MeleeBasicSwing")
	t.assert_true(swing is Area2D, "basic melee attack creates an Area2D hitbox")
	if swing != null:
		t.assert_true(swing.get_node_or_null("CollisionShape2D") is CollisionShape2D, "basic melee hitbox has collision")
		t.assert_true(swing.lifetime_seconds > 0.0, "basic melee hitbox has a bounded lifetime")
		swing.body_entered.emit(target)
		swing.body_entered.emit(target)
		t.assert_equal(target.hit_count, 1, "basic swing damages each target once")
		t.assert_equal(player.combat_state.energy, 1, "basic effective hit restores one energy")
	player._start_basic_attack()
	player._start_basic_attack()
	t.assert_equal(combo_clips, [&"melee_basic_1", &"melee_basic_2", &"melee_basic_3"], "three-hit chain selects three distinct clips")
	var combo_styles: Dictionary[StringName, bool] = {}
	for child in player.get_children():
		if child is PlayerCombatEffect and child.kind == PlayerCombatEffect.Kind.MELEE_HITBOX:
			combo_styles[child.visual_style] = true
	t.assert_true(combo_styles.has(&"melee_basic_1") and combo_styles.has(&"melee_basic_2") and combo_styles.has(&"melee_basic_3"), "three-hit chain emits three distinct effect styles")

	var clip_regions: Dictionary[String, bool] = {}
	for clip in [&"melee_basic_1", &"melee_basic_2", &"melee_basic_3", &"melee_q", &"melee_e", &"melee_r", &"ranged_basic_attack", &"ranged_q", &"ranged_e", &"ranged_r", &"hit", &"death"]:
		var region := player.visual_region_for_clip(clip, 0)
		clip_regions[str(region)] = true
		t.assert_true(region.end.x <= 1224.0 and region.end.y <= 1285.0, "%s region stays within the player atlas" % clip)
	t.assert_equal(clip_regions.size(), 12, "attacks, abilities, hit and death use distinct atlas regions")

	player.combat_state.switch_form()
	player.combat_state.energy = 9
	player.abilities = [_ranged_q()]
	player._cast_skill(0)
	var projectile := player.get_node_or_null("镇魂钉Projectile")
	t.assert_true(projectile is Area2D, "ranged cast creates a projectile")
	if projectile != null:
		t.assert_true(projectile.get_node_or_null("CollisionShape2D") is CollisionShape2D, "projectile has collision")
		t.assert_true(projectile.movement_velocity.x > 0.0, "projectile moves forward")
		t.assert_true(projectile.lifetime_seconds > 0.0, "projectile has a bounded lifetime")
		projectile.body_entered.emit(target)
		t.assert_equal(target.hit_count, 2, "projectile damages its collision target")

	var control_target := ControlTarget.new()
	var control_hurtbox := _hurtbox_for(control_target)
	player.abilities = [_ranged_control()]
	player.combat_state.energy = 9
	player._cast_skill(0)
	var control_projectile := player.get_node_or_null("缚灵符Projectile")
	if control_projectile != null:
		control_projectile.area_entered.emit(control_hurtbox)
		t.assert_equal(control_target.control_seconds, 1.5, "缚灵符 applies its control duration to valid targets")
		t.assert_equal(control_target.hit_count, 1, "hurtbox collision damages its combat-owner root")

	var confirmed_controls := [0]
	player.control_confirmed.connect(func() -> void: confirmed_controls[0] += 1)
	var real_enemy := EnemyScript.new()
	var real_enemy_hurtbox := _hurtbox_for(real_enemy)
	player.combat_state.energy = 9
	player.combat_state.cooldown_ends.clear()
	player._cast_skill(0)
	t.assert_equal(confirmed_controls[0], 0, "control confirmation does not play at cast time")
	var confirmed_projectile := player.get_node_or_null("缚灵符Projectile")
	if confirmed_projectile != null:
		confirmed_projectile.area_entered.emit(real_enemy_hurtbox)
		t.assert_equal(confirmed_controls[0], 1, "control confirmation occurs after successful target application")

	var interrupt_player := PlayerScript.new()
	interrupt_player._ready()
	interrupt_player.abilities = [_melee_interrupt()]
	interrupt_player._cast_skill(0)
	var interrupt_hitbox := interrupt_player.get_node_or_null("镇势Hitbox")
	if interrupt_hitbox != null:
		interrupt_hitbox.area_entered.emit(control_hurtbox)
		t.assert_true(control_target.interrupted, "镇势 interrupts an interruptible target action")

	var recovery_player := PlayerScript.new()
	recovery_player._ready()
	var recovery_target := DamageTarget.new()
	var recovery_hurtbox := _hurtbox_for(recovery_target)
	recovery_player._start_basic_attack()
	var recovery_swing := recovery_player.get_node_or_null("MeleeBasicSwing")
	if recovery_swing != null:
		recovery_swing.area_entered.emit(recovery_hurtbox)
		recovery_swing.area_entered.emit(recovery_hurtbox)
		t.assert_equal(recovery_target.hit_count, 1, "hurtbox is deduplicated by combat owner")
		t.assert_equal(recovery_player.combat_state.energy, 1, "melee recovery receives the resolved combat owner")
	var received_damage := [0.0]
	recovery_player.damage_received.connect(func(amount: float) -> void: received_damage[0] += amount)
	recovery_player.take_damage(12.0)
	t.assert_equal(received_damage[0], 10.56, "player hit feedback reports damage after melee-form reduction")
	t.assert_equal(recovery_player._action_visual_clip, &"hit", "confirmed nonlethal player damage selects the hit clip")
	recovery_player.take_damage(1000.0)
	t.assert_equal(recovery_player._action_visual_clip, &"death", "lethal player damage selects the death clip")
	player.free()
	interrupt_player.free()
	recovery_player.free()
	target.free()
	control_target.free()
	recovery_target.free()
	real_enemy.free()


func _ranged_q() -> AbilityData:
	var ability := AbilityDataScript.new()
	ability.id = &"镇魂钉"
	ability.form = AbilityDataScript.Form.RANGED
	ability.energy_cost = 3
	ability.damage_multiplier = 1.6
	return ability


func _ranged_control() -> AbilityData:
	var ability := AbilityDataScript.new()
	ability.id = &"缚灵符"
	ability.form = AbilityDataScript.Form.RANGED
	ability.energy_cost = 4
	ability.control_seconds = 1.5
	return ability


func _melee_interrupt() -> AbilityData:
	var ability := AbilityDataScript.new()
	ability.id = &"镇势"
	ability.form = AbilityDataScript.Form.MELEE
	ability.can_interrupt = true
	return ability
