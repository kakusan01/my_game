extends RefCounted

const CombatResolverScript = preload("res://systems/combat_resolver.gd")
const EnemyScript = preload("res://actors/enemies/enemy.gd")
const BossRedYanScript = preload("res://actors/enemies/boss_red_yan.gd")


func run(t) -> void:
	var hit := {
		"damage": 18.0,
		"control_seconds": 1.5,
		"can_interrupt": true,
	}
	var defender := {
		"defense": 3.0,
		"health": 100.0,
		"interruptible_until": 2.0,
	}
	var outcome = CombatResolverScript.resolve(hit, defender, 1.0)
	t.assert_true(outcome.damage > 0.0, "successful hit deals damage")
	t.assert_equal(outcome.control_seconds, 1.5, "control duration is retained")
	t.assert_true(outcome.interrupted, "interruptible cast is interrupted")

	var enemy := EnemyScript.new()
	enemy.max_health = 20.0
	enemy.health = 20.0
	enemy.take_damage(25.0, null)
	t.assert_true(enemy.is_defeated, "enemy target contract accepts player take_damage calls")

	var boss := BossRedYanScript.new()
	boss.max_health = 100.0
	boss.health = 60.0
	boss.refresh_phase(4.0)
	t.assert_equal(boss.phase, 2, "Red Yan enters ghostfire phase below 67 percent health")
	boss.health = 30.0
	boss.refresh_phase(5.0)
	t.assert_equal(boss.phase, 3, "Red Yan enters alternating phase below 34 percent health")
	t.assert_true(boss.is_transition_invulnerable(5.79), "phase transition grants a brief invulnerability window")
	t.assert_true(not boss.is_transition_invulnerable(5.81), "phase transition invulnerability never exceeds 0.8 seconds")
	enemy.free()
	boss.free()
