extends RefCounted

const AbilityDataScript = preload("res://domain/ability_data.gd")
const PlayerScript = preload("res://actors/player/player.gd")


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


func run(t) -> void:
	var player := PlayerScript.new()
	player._ready()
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
	player.abilities = [_ranged_control()]
	player.combat_state.energy = 9
	player._cast_skill(0)
	var control_projectile := player.get_node_or_null("缚灵符Projectile")
	if control_projectile != null:
		control_projectile.body_entered.emit(control_target)
		t.assert_equal(control_target.control_seconds, 1.5, "缚灵符 applies its control duration to valid targets")

	var interrupt_player := PlayerScript.new()
	interrupt_player._ready()
	interrupt_player.abilities = [_melee_interrupt()]
	interrupt_player._cast_skill(0)
	var interrupt_hitbox := interrupt_player.get_node_or_null("镇势Hitbox")
	if interrupt_hitbox != null:
		interrupt_hitbox.body_entered.emit(control_target)
		t.assert_true(control_target.interrupted, "镇势 interrupts an interruptible target action")
	player.free()
	interrupt_player.free()
	target.free()
	control_target.free()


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
