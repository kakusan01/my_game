extends RefCounted

const BossRedYanScript = preload("res://actors/enemies/boss_red_yan.gd")
const EnemyScript = preload("res://actors/enemies/enemy.gd")
const FixedRandomSourceScript = preload("res://domain/fixed_random_source.gd")
const GameSaveScript = preload("res://domain/game_save.gd")
const GameStateScript = preload("res://autoload/game_state.gd")
const ItemDataScript = preload("res://domain/item_data.gd")
const InventoryPanelScript = preload("res://ui/inventory_panel.gd")
const LevelDirectorScript = preload("res://systems/level_director.gd")
const LevelInteractionScript = preload("res://systems/level_interaction.gd")
const LootServiceScript = preload("res://domain/loot_service.gd")
const PlayerScript = preload("res://actors/player/player.gd")
const SavePanelScript = preload("res://ui/save_panel.gd")


func run(t) -> void:
	_test_enemy_and_boss_attacks_damage_player(t)
	_test_player_growth_defense_and_respawn(t)
	_test_save_publications_preserve_current_health(t)
	_test_checkpoint_recovery_observes_potion_heal_speed(t)
	_test_first_clear_rewards_and_runtime_common_catalog(t)
	_test_dual_form_contract(t)
	_test_only_ranged_skills_activate_five_piece_guard(t)
	_test_level_has_world_interactions_and_encounter_gates(t)
	_test_first_clear_pacing_model(t)
	_test_saved_world_seal_interaction_stays_cleared(t)


func _test_enemy_and_boss_attacks_damage_player(t) -> void:
	var player = PlayerScript.new()
	var enemy = EnemyScript.new()
	enemy.attack_damage = 14.0
	var before: float = player.health
	enemy.resolve_attack(player)
	t.assert_true(player.health < before, "a normal enemy attack calls Player.take_damage")

	var boss = BossRedYanScript.new()
	boss.attack_damage = 18.0
	for phase in [1, 2, 3]:
		boss.phase = phase
		before = player.health
		boss.resolve_phase_attack(player)
		t.assert_true(player.health < before, "every Boss phase action produces player damage")
	player.free()
	enemy.free()
	boss.free()


func _test_player_growth_defense_and_respawn(t) -> void:
	var player = PlayerScript.new()
	var save = GameSaveScript.new()
	save.level = 4
	save.seals.append_array([&"energy_capacity", &"dodge_invulnerability", &"control_duration"])
	player.apply_progression(save)
	t.assert_equal(player.max_health, 136.0, "levels increase maximum health")
	t.assert_equal(player.combat_state.energy_cap, 11, "energy-cap seal changes the live combat state")
	t.assert_true(player.dodge_duration > 0.22, "dodge seal extends live invulnerability")

	player.apply_equipment_stats({&"defense": 20.0, &"attack": 5.0, &"energy_recovery": 1.0})
	var melee_damage: float = player.preview_incoming_damage(100.0)
	player.combat_state.switch_form()
	var ranged_damage: float = player.preview_incoming_damage(100.0)
	t.assert_true(melee_damage < ranged_damage, "melee form grants its required twelve-percent defense")
	t.assert_true(ranged_damage < 100.0, "equipment defense reduces incoming damage")
	t.assert_true(player.attack_damage_for_form(false, 1.0) > 10.0, "level and equipment attack change real outgoing damage")
	t.assert_true(player.attack_damage_for_form(true, 1.0) > player.attack_damage_for_form(false, 1.0), "ranged basic damage is higher than melee")
	player.apply_equipment_stats({&"critical_chance": 0.5, &"control_duration": 0.5, &"potion_heal_speed": 0.2})
	t.assert_true(player.attack_damage_for_form(false, 0.0) > player.attack_damage_for_form(false, 1.0), "critical chance changes real attack damage")
	t.assert_equal(player.control_duration_for(1.0), 1.75, "equipment and seal control duration change real effects")
	player.health = 50.0
	t.assert_equal(player.recover_health(10.0), 12.0, "the residual-moon sustain set changes real recovery")

	player.health = 0.0
	player.is_defeated = true
	player.velocity = Vector2(200, -300)
	player.combat_state.energy = 0
	player.respawn_at(Vector2(640, 320))
	t.assert_equal(player.health, player.max_health, "respawn restores health")
	t.assert_true(not player.is_defeated and player.velocity == Vector2.ZERO, "respawn clears defeat and physical state")
	t.assert_equal(player.position, Vector2(640, 320), "respawn uses the latest checkpoint position")
	player.free()


func _test_save_publications_preserve_current_health(t) -> void:
	var state = GameStateScript.new()
	var player = PlayerScript.new()
	player._ready()
	state.save_changed.connect(player._on_game_save_changed.bind(state))
	var loaded_save = GameSaveScript.new()
	loaded_save.level = 4
	var save_panel = SavePanelScript.new()
	save_panel.game_state = state
	save_panel._apply_save(loaded_save)
	t.assert_equal(player.max_health, 136.0, "save progression updates maximum health")
	t.assert_equal(player.health, 136.0, "a level-four save loaded after player ready starts at full computed health")
	player.health = 40.0
	loaded_save.level = 5
	state.set_save(loaded_save)
	t.assert_equal(player.max_health, 148.0, "later save publications still recompute maximum health")
	t.assert_equal(player.health, 40.0, "raising maximum health after initialization preserves current health")
	state.set_save(loaded_save)
	t.assert_equal(player.health, 40.0, "repeated save publication cannot heal the player")
	player.health = 120.0
	loaded_save.level = 1
	state.set_save(loaded_save)
	t.assert_equal(player.health, 100.0, "lower maximum health clamps current health")
	save_panel.free()
	player.free()
	state.free()


func _test_checkpoint_recovery_observes_potion_heal_speed(t) -> void:
	var root := Node2D.new()
	var director = LevelDirectorScript.new()
	director.name = "Director"
	root.add_child(director)
	var checkpoint = LevelInteractionScript.new()
	checkpoint.kind = LevelInteractionScript.Kind.CHECKPOINT
	checkpoint.interaction_id = &"recovery_test"
	root.add_child(checkpoint)

	var baseline_player = PlayerScript.new()
	baseline_player.health = 40.0
	checkpoint.activate(baseline_player)
	t.assert_equal(baseline_player.health, 40.0, "checkpoint activation starts recovery instead of erasing the rate difference with an instant full heal")
	if checkpoint.has_method("_process"):
		checkpoint._process(1.0)
	else:
		t.assert_true(false, "checkpoint has a real timed gameplay recovery process")
	t.assert_equal(baseline_player.health, 60.0, "checkpoint restores twenty health during its first second")

	var sealed_player = PlayerScript.new()
	var save = GameSaveScript.new()
	save.seals.append(&"potion_heal_speed")
	sealed_player.apply_progression(save)
	sealed_player.health = 40.0
	checkpoint.activate(sealed_player)
	if checkpoint.has_method("_process"):
		checkpoint._process(1.0)
	t.assert_equal(sealed_player.health, 64.0, "potion recovery seal makes the activated checkpoint restore twenty percent faster")
	if checkpoint.has_method("_process"):
		checkpoint._process(1.5)
	t.assert_equal(sealed_player.health, sealed_player.max_health, "sealed checkpoint recovery completes within two and a half seconds")
	if checkpoint.has_method("_process"):
		checkpoint.activate(baseline_player)
		checkpoint._process(1.5)
	t.assert_equal(baseline_player.health, 90.0, "unsealed checkpoint recovery is still incomplete after the same total duration")
	baseline_player.free()
	sealed_player.free()
	root.free()


func _test_first_clear_rewards_and_runtime_common_catalog(t) -> void:
	var catalog: Array[ItemData] = LevelDirectorScript.load_runtime_item_catalog()
	var service = LootServiceScript.new(catalog)
	var common := service.roll_common(FixedRandomSourceScript.new([0.14, 0.0]))
	t.assert_equal(common.size(), 1, "the live 15-percent common roll yields an item")
	t.assert_equal(common[0].rarity, ItemDataScript.Rarity.WHITE, "the live common item is white")
	t.assert_true(common[0].slot != ItemDataScript.Slot.MELEE_WEAPON, "the live common item is not a melee weapon")
	var inventory = InventoryPanelScript.new()
	t.assert_true(inventory._item_for_id(common[0].id) != null, "common drops are visible and equippable in the run inventory")
	inventory.free()

	var rewards := service.roll_boss(&"red_yan", 1, FixedRandomSourceScript.new([0.99, 0.99, 0.99]))
	t.assert_true(rewards.materials.get(&"red_yan_core", 0) >= 2, "first Boss clear grants enough core material to craft the blade")
	var residual_purple_slots: Dictionary = {}
	for item in rewards.items:
		if item.rarity == ItemDataScript.Rarity.PURPLE and item.set_id == &"residual_moon":
			residual_purple_slots[item.slot] = true
	t.assert_true(residual_purple_slots.size() >= 2, "first Boss clear guarantees two distinct purple residual-moon pieces")


func _test_dual_form_contract(t) -> void:
	var player = PlayerScript.new()
	player.velocity = Vector2.ZERO
	player.perform_gale_dash()
	t.assert_true(absf(player.velocity.x) >= player.dodge_speed, "回风斩 performs a real dash")
	player.begin_guard()
	t.assert_true(player.is_guarding(), "镇势 opens a real guard window")
	var enemy = EnemyScript.new()
	var enemy_health: float = enemy.health
	player.take_damage(12.0, enemy)
	t.assert_true(enemy.health < enemy_health, "a guarded hit counters its attacker")
	player.free()
	enemy.free()


func _test_only_ranged_skills_activate_five_piece_guard(t) -> void:
	var player = PlayerScript.new()
	player.apply_equipment_stats({
		&"ranged_hit_damage_reduction": 1.0,
		&"ranged_hit_damage_reduction_duration": 3.0,
	})
	player.combat_state.switch_form()
	var target = EnemyScript.new()
	player._spawn_ranged_basic_effect()
	var basic_projectile := player.get_node_or_null("RangedBasicProjectile")
	t.assert_true(basic_projectile != null, "ranged basic creates a combat effect")
	if basic_projectile != null:
		basic_projectile.body_entered.emit(target)
	t.assert_equal(player.preview_incoming_damage(100.0), 100.0, "ranged basic hits do not activate the five-piece skill guard")

	var ranged_q := load("res://data/abilities/ranged_q.tres") as AbilityData
	player._spawn_skill_effect(ranged_q)
	var skill_projectile := player.get_node_or_null("镇魂钉Projectile")
	t.assert_true(skill_projectile != null, "ranged Q creates a skill combat effect")
	if skill_projectile != null:
		skill_projectile.body_entered.emit(target)
	t.assert_equal(player.preview_incoming_damage(100.0), 75.0, "ranged Q/E/R skill hits activate the five-piece skill guard")
	player.free()
	target.free()


func _test_level_has_world_interactions_and_encounter_gates(t) -> void:
	var scene := load("res://scenes/residual_moon_shrine.tscn") as PackedScene
	var level := scene.instantiate()
	t.assert_true(level.find_child("FlowPanel", true, false) == null, "release level removes global debug action buttons")
	t.assert_true(level.find_children("*", "LevelInteraction", true, false).size() >= 4, "seals, checkpoint, and altar are world-located interactions")
	var enemy_count := _count_group(level, &"level_enemy")
	var gate_count := _count_group(level, &"encounter_gate")
	t.assert_true(enemy_count >= 15, "level contains sustained three-wave, elite, and Boss pacing")
	t.assert_true(gate_count >= 3, "three encounter gates structure wave progression")
	t.assert_equal(_count_group(level, &"boss_progression_gate"), 1, "both world seals control a real Boss gate")
	var director = level.get_node("Director")
	t.assert_true(director.common_experience >= 45, "wave experience exposes early level milestones")
	t.assert_true(director.get("seal_event_experience") != null and director.get("seal_event_experience") >= 75, "stage interactions contribute meaningful progression")
	level.free()


func _test_first_clear_pacing_model(t) -> void:
	if not ResourceLoader.exists("res://systems/first_clear_pacing_model.gd"):
		t.assert_true(false, "a deterministic first-clear pacing model exists")
		return
	var pacing_script := load("res://systems/first_clear_pacing_model.gd") as Script
	t.assert_true(pacing_script != null, "a deterministic first-clear pacing model exists")
	if pacing_script == null:
		return
	var scene := load("res://scenes/residual_moon_shrine.tscn") as PackedScene
	var level := scene.instantiate()
	var estimate: Dictionary = pacing_script.estimate(level)
	t.assert_equal(estimate.get(&"enemy_health", 0.0), 936.0, "pacing reads the live enemies' total health")
	t.assert_equal(estimate.get(&"wave_count", 0), 3, "pacing reads the three live encounter waves")
	t.assert_equal(estimate.get(&"interaction_count", 0), 4, "pacing reads all required world interactions")
	t.assert_equal(estimate.get(&"progression_gate_count", 0), 4, "pacing reads wave and Boss progression gates")
	var total_seconds: float = estimate.get(&"total_seconds", 0.0)
	t.assert_true(total_seconds >= 900.0 and total_seconds <= 1200.0, "normal first-clear estimate is within fifteen to twenty minutes")

	var first_enemy := _find_first_enemy(level)
	if first_enemy != null:
		first_enemy.max_health += 60.0
	var tougher_estimate: Dictionary = pacing_script.estimate(level)
	t.assert_equal(
		roundi(tougher_estimate.get(&"total_seconds", 0.0) - total_seconds),
		10,
		"sixty additional enemy health adds ten seconds at the documented expected DPS"
	)
	level.free()


func _find_first_enemy(root: Node) -> Enemy:
	if root is Enemy:
		return root
	for child in root.get_children():
		var found := _find_first_enemy(child)
		if found != null:
			return found
	return null


func _count_group(root: Node, group: StringName) -> int:
	var count := 1 if root.is_in_group(group) else 0
	for child in root.get_children():
		count += _count_group(child, group)
	return count


func _test_saved_world_seal_interaction_stays_cleared(t) -> void:
	var root := Node2D.new()
	var director = LevelDirectorScript.new()
	director.name = "Director"
	root.add_child(director)
	var save = GameSaveScript.new()
	save.seals.append(&"gate_seal")
	director.bind_save(save)
	var interaction = LevelInteractionScript.new()
	interaction.kind = LevelInteractionScript.Kind.SEAL
	interaction.interaction_id = &"gate_seal"
	root.add_child(interaction)
	interaction._ready()
	t.assert_true(not interaction.visible and not interaction.monitoring, "a saved seal does not reappear as an active world interaction")
	root.free()
