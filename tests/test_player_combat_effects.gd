extends RefCounted

const AbilityDataScript = preload("res://domain/ability_data.gd")
const PlayerScript = preload("res://actors/player/player.gd")


class DamageTarget extends Node2D:
	var damage_taken := 0.0
	var hit_count := 0

	func take_damage(amount: float, _source: Node) -> void:
		damage_taken += amount
		hit_count += 1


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
	player.free()
	target.free()


func _ranged_q() -> AbilityData:
	var ability := AbilityDataScript.new()
	ability.id = &"镇魂钉"
	ability.form = AbilityDataScript.Form.RANGED
	ability.energy_cost = 3
	ability.damage_multiplier = 1.6
	return ability
