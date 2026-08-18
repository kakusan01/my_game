extends RefCounted

const FixedRandomSourceScript = preload("res://domain/fixed_random_source.gd")
const GameSaveScript = preload("res://domain/game_save.gd")
const ItemDataScript = preload("res://domain/item_data.gd")
const LevelDirectorScript = preload("res://systems/level_director.gd")
const LootServiceScript = preload("res://domain/loot_service.gd")


func run(t) -> void:
	_test_seals_and_checkpoint(t)
	_test_save_backed_seals_and_scene_sync(t)
	_test_switching_saves_rebuilds_cleansed_seals(t)
	_test_death_resets_encounters_but_not_progress(t)
	_test_common_enemy_loot(t)
	_test_boss_completion_grants_rewards(t)


func _test_seals_and_checkpoint(t) -> void:
	var director = LevelDirectorScript.new()
	director.cleanse_seal(&"gate_seal")
	t.assert_true(director.is_seal_cleansed(&"gate_seal"), "cleaned seal persists")
	director.set_checkpoint(&"corridor_altar", Vector2(640, 320))
	t.assert_equal(director.respawn_checkpoint_id(), &"corridor_altar", "death returns to latest altar")
	t.assert_equal(director.respawn_position(), Vector2(640, 320), "altar position is used for respawn")


func _test_save_backed_seals_and_scene_sync(t) -> void:
	var save = GameSaveScript.new()
	var first_director = LevelDirectorScript.new()
	first_director.bind_save(save)
	var seal = StaticBody2D.new()
	seal.collision_layer = 1
	first_director.register_seal(&"gate_seal", seal)
	first_director.cleanse_seal(&"gate_seal")
	t.assert_true(save.seals.has(&"gate_seal"), "cleansed level seal is saved")
	t.assert_true(not seal.visible, "cleansed seal is hidden in the scene")
	t.assert_equal(seal.collision_layer, 0, "cleansed seal no longer blocks traversal")

	var restored_director = LevelDirectorScript.new()
	restored_director.bind_save(save)
	t.assert_true(restored_director.is_seal_cleansed(&"gate_seal"), "new director restores level seals from save")
	seal.free()


func _test_switching_saves_rebuilds_cleansed_seals(t) -> void:
	var save_a = GameSaveScript.new()
	save_a.seals.append(&"gate_seal")
	var save_b = GameSaveScript.new()
	var director = LevelDirectorScript.new()
	var seal = StaticBody2D.new()
	seal.collision_layer = 3
	seal.collision_mask = 5
	director.register_seal(&"gate_seal", seal)

	director.bind_save(save_a)
	t.assert_true(director.is_seal_cleansed(&"gate_seal"), "save A restores its cleansed seal")
	t.assert_true(not seal.visible, "save A hides its cleansed seal")
	director.bind_save(save_b)
	t.assert_true(not director.is_seal_cleansed(&"gate_seal"), "save B does not inherit save A's cleansed seal")
	t.assert_true(seal.visible, "save B restores its uncleansed seal in the scene")
	t.assert_equal(seal.collision_layer, 3, "save B restores the seal collision layer")
	t.assert_equal(seal.collision_mask, 5, "save B restores the seal collision mask")

	director.cleanse_seal(&"gate_seal")
	t.assert_true(director.is_seal_cleansed(&"gate_seal"), "save B can cleanse the restored seal")
	t.assert_true(save_b.seals.has(&"gate_seal"), "save B persists its own cleanse")
	t.assert_equal(save_a.seals.size(), 1, "cleansing save B does not mutate save A")
	t.assert_true(not seal.visible, "cleansing save B hides the seal again")
	seal.free()


func _test_death_resets_encounters_but_not_progress(t) -> void:
	var save = GameSaveScript.new()
	save.experience = 75
	save.materials[&"red_yan_core"] = 1
	save.seals.append(&"growth_seal")
	var director = LevelDirectorScript.new()
	director.bind_save(save)
	director.cleanse_seal(&"moon_seal")
	director.register_enemy(&"wisp_01")
	director.mark_enemy_defeated(&"wisp_01")
	director.handle_player_death()
	t.assert_true(not director.is_enemy_defeated(&"wisp_01"), "normal enemies respawn after death")
	t.assert_true(director.is_seal_cleansed(&"moon_seal"), "cleansed seals survive death")
	t.assert_equal(save.experience, 50, "death preserves post-cleanse experience remainder")
	t.assert_equal(save.level, 2, "death preserves the level earned from a seal event")
	t.assert_equal(save.materials[&"red_yan_core"], 1, "death preserves materials")
	t.assert_true(save.seals.has(&"growth_seal"), "death preserves progression seals")


func _test_common_enemy_loot(t) -> void:
	var white_item = ItemDataScript.new()
	white_item.id = &"common_robes"
	white_item.slot = ItemDataScript.Slot.ARMOR
	white_item.rarity = ItemDataScript.Rarity.WHITE
	var director = LevelDirectorScript.new()
	director.bind_save(GameSaveScript.new())
	director.configure_loot(LootServiceScript.new([white_item]), FixedRandomSourceScript.new([0.0, 0.0]))
	director.on_enemy_died(&"wisp_01", false)
	t.assert_true(director.save.owned_item_ids.has(&"common_robes"), "common enemy rolls and grants white loot")


func _test_boss_completion_grants_rewards(t) -> void:
	var lamp_box = ItemDataScript.new()
	lamp_box.id = &"red_yan_lamp_box"
	lamp_box.slot = ItemDataScript.Slot.BELL
	lamp_box.rarity = ItemDataScript.Rarity.GREEN
	lamp_box.set_id = &"residual_moon"
	var director = LevelDirectorScript.new()
	director.bind_save(GameSaveScript.new())
	director.configure_loot(LootServiceScript.new([lamp_box]), FixedRandomSourceScript.new([0.0, 0.0]))
	director.on_enemy_died(&"red_yan", true)
	t.assert_true(director.chapter_is_completed(), "Red Yan completes the chapter")
	t.assert_equal(director.save.materials[&"red_yan_core"], 2, "Red Yan grants enough material for the first blade")
	t.assert_true(director.save.owned_item_ids.has(&"red_yan_lamp_box"), "rolled lamp box is revealed and owned")
