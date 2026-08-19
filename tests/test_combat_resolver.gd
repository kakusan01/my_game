extends RefCounted

const CombatResolverScript = preload("res://systems/combat_resolver.gd")
const EnemyScript = preload("res://actors/enemies/enemy.gd")
const BossRedYanScript = preload("res://actors/enemies/boss_red_yan.gd")
const EnemyProjectileScript = preload("res://actors/enemies/enemy_projectile.gd")
const EnemyTelegraphScript = preload("res://actors/enemies/enemy_telegraph.gd")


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
	enemy.apply_control(1.5)
	t.assert_true(enemy.controlled_until > Time.get_ticks_msec() / 1000.0, "enemy contract accepts control effects")
	enemy._physics_process(0.0)
	t.assert_equal(enemy.last_rendered_state, EnemyScript.AiState.CONTROLLED, "controlled state renders before its early return")
	enemy.interruptible_until = Time.get_ticks_msec() / 1000.0 + 1.0
	enemy.interrupt_action()
	t.assert_true(enemy.attack_ready_at > Time.get_ticks_msec() / 1000.0, "interruptible enemy actions are interrupted by the target contract")
	var enemy_damage_events := [0]
	enemy.damage_received.connect(func(_amount: float) -> void: enemy_damage_events[0] += 1)
	enemy.take_damage(25.0, null)
	t.assert_true(enemy.is_defeated, "enemy target contract accepts player take_damage calls")
	t.assert_equal(enemy_damage_events[0], 1, "enemy generic hit feedback follows confirmed damage")
	enemy._physics_process(0.0)
	t.assert_equal(enemy.last_rendered_state, EnemyScript.AiState.DEAD, "death state renders before its early return")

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
	var boss_regions: Dictionary[String, bool] = {}
	for boss_phase in [1, 2, 3]:
		boss.phase = boss_phase
		for state in [EnemyScript.AiState.IDLE, EnemyScript.AiState.TELEGRAPHING, EnemyScript.AiState.CONTROLLED, EnemyScript.AiState.HIT, EnemyScript.AiState.DEAD]:
			var region := boss.visual_region_for_state(state)
			t.assert_true(region.position.x >= 0.0 and region.position.y >= 0.0 and region.end.x <= 1536.0 and region.end.y <= 1024.0, "Boss phase/state rect stays inside atlas")
			boss_regions[str(region)] = true
	t.assert_equal(boss_regions.size(), 15, "Boss phase/state table never overlaps")
	var lamp_wisp := EnemyScript.new()
	lamp_wisp.archetype = EnemyScript.Archetype.LAMP_WISP
	var player_target := Node2D.new()
	player_target.global_position = Vector2(200.0, 0.0)
	lamp_wisp.set_target(player_target)
	lamp_wisp._run_lamp_wisp(10.0, Vector2(200.0, 0.0), 200.0)
	var lamp_projectile := lamp_wisp.get_node_or_null("LampWispProjectile")
	t.assert_true(lamp_projectile is Area2D, "lamp wisp creates a real projectile")
	if lamp_projectile != null:
		t.assert_true(lamp_projectile.get_node_or_null("CollisionShape2D") is CollisionShape2D, "lamp projectile has collision")
		t.assert_true(lamp_projectile.lifetime_seconds > 0.0, "lamp projectile has a bounded lifetime")
		t.assert_true(lamp_projectile.movement_velocity.length() > 0.0, "lamp projectile moves slowly toward its target")

	var telegraph := EnemyTelegraphScript.new()
	telegraph.show_telegraph(&"contract_rift", Color("4b174f"))
	t.assert_true(telegraph.is_warning_visible(), "contract-rift telegraph creates a visible warning")
	t.assert_true(telegraph.color.r < 0.4 and telegraph.color.b > 0.2, "boss warning uses a purple-black visual")
	var visual_enemy := EnemyScript.new()
	visual_enemy._ready()
	visual_enemy.action_telegraphed.emit(&"soul_claw", Color("6c8ee8"))
	t.assert_true(visual_enemy.get_node_or_null("Telegraph_soul_claw") is Node2D, "enemy action signals create an in-game telegraph node")
	enemy.free()
	boss.free()
	lamp_wisp.free()
	player_target.free()
	telegraph.free()
	visual_enemy.free()
