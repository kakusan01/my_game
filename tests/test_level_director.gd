extends RefCounted

const FixedRandomSourceScript = preload("res://domain/fixed_random_source.gd")
const GameSaveScript = preload("res://domain/game_save.gd")
const ItemDataScript = preload("res://domain/item_data.gd")
const LevelDirectorScript = preload("res://systems/level_director.gd")
const LootServiceScript = preload("res://domain/loot_service.gd")


func run(t) -> void:
	_test_seals_and_checkpoint(t)
	_test_death_resets_encounters_but_not_progress(t)
	_test_boss_completion_grants_rewards(t)


func _test_seals_and_checkpoint(t) -> void:
	var director = LevelDirectorScript.new()
	director.cleanse_seal(&"gate_seal")
	t.assert_true(director.is_seal_cleansed(&"gate_seal"), "cleaned seal persists")
	director.set_checkpoint(&"corridor_altar", Vector2(640, 320))
	t.assert_equal(director.respawn_checkpoint_id(), &"corridor_altar", "death returns to latest altar")
	t.assert_equal(director.respawn_position(), Vector2(640, 320), "altar position is used for respawn")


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
	t.assert_equal(save.experience, 75, "death preserves experience")
	t.assert_equal(save.materials[&"red_yan_core"], 1, "death preserves materials")
	t.assert_true(save.seals.has(&"growth_seal"), "death preserves progression seals")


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
	t.assert_equal(director.save.materials[&"red_yan_core"], 1, "Red Yan grants its material")
	t.assert_true(director.save.owned_item_ids.has(&"red_yan_lamp_box"), "rolled lamp box is revealed and owned")
