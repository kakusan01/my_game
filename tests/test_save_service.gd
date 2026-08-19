extends RefCounted

const GameSaveScript = preload("res://domain/game_save.gd")
const SaveServiceScript = preload("res://domain/save_service.gd")
const SavePanelScene = preload("res://ui/save_panel.tscn")
const GameStateScript = preload("res://autoload/game_state.gd")


func run(t) -> void:
	_test_json_round_trip_preserves_every_known_slot(t)
	_test_malformed_or_partial_json_uses_safe_defaults(t)
	_test_legacy_weapon_key_migrates_to_melee_weapon(t)
	_test_file_round_trip(t)
	_test_strict_import_rejects_invalid_values_without_a_save(t)
	_test_missing_and_malformed_files_are_distinct_from_loaded_saves(t)
	_test_restore_preserves_active_session_until_a_valid_save_loads(t)


func _test_json_round_trip_preserves_every_known_slot(t) -> void:
	var service := SaveServiceScript.new()
	var encoded := service.export_json(_save_with_equipment())
	var result := service.try_import_json(encoded)
	t.assert_equal(result[&"status"], SaveServiceScript.LoadStatus.LOADED, "valid export is accepted for import")
	var restored: GameSave = result[&"save"]
	t.assert_equal(restored.level, 6, "save level round-trips")
	t.assert_equal(restored.equipped[&"melee_weapon"], &"residual_blade", "melee weapon round-trips")
	t.assert_equal(restored.equipped[&"ranged_artifact"], &"red_yan_lamp_box", "ranged artifact round-trips")
	t.assert_equal(restored.equipped[&"armor"], &"residual_moon_robes", "armor round-trips")
	t.assert_equal(restored.equipped[&"bell"], &"residual_moon_bell", "bell round-trips")
	t.assert_equal(restored.equipped[&"boots"], &"residual_moon_boots", "boots round-trips")


func _test_malformed_or_partial_json_uses_safe_defaults(t) -> void:
	var service := SaveServiceScript.new()
	var malformed := service.import_json("not json")
	t.assert_equal(malformed.version, GameSaveScript.CURRENT_VERSION, "bad save uses current safe version")
	t.assert_equal(malformed.level, 1, "bad save starts at level one")
	var partial := service.import_json('{"version": 1, "level": 3, "unknown": "ignored"}')
	t.assert_equal(partial.level, 3, "known partial field restores")
	t.assert_equal(partial.equipped.size(), 5, "missing equipment slots receive defaults")


func _test_legacy_weapon_key_migrates_to_melee_weapon(t) -> void:
	var service := SaveServiceScript.new()
	var migrated := service.import_json('{"version": 0, "owned_item_ids": ["residual_blade"], "equipped": {"weapon": "residual_blade"}}')
	t.assert_equal(migrated.version, GameSaveScript.CURRENT_VERSION, "legacy save migrates to current version")
	t.assert_equal(migrated.equipped[&"melee_weapon"], &"residual_blade", "legacy weapon migrates to melee weapon")


func _test_file_round_trip(t) -> void:
	var service := _test_service()
	var source := _save_with_equipment()
	t.assert_equal(service.save_game(source), OK, "save writes to the user save path")
	var result := service.try_load_game()
	var restored: GameSave = result[&"save"]
	t.assert_equal(result[&"status"], SaveServiceScript.LoadStatus.LOADED, "saved file reports a loaded save")
	t.assert_equal(restored.level, 6, "saved file restores level")
	t.assert_equal(restored.equipped[&"boots"], &"residual_moon_boots", "saved file restores equipment")
	_delete_test_file(service.save_path)


func _test_strict_import_rejects_invalid_values_without_a_save(t) -> void:
	var service := SaveServiceScript.new()
	var invalid_type := service.try_import_json('{"version": 1, "level": []}')
	t.assert_equal(invalid_type[&"status"], SaveServiceScript.LoadStatus.INVALID, "wrong scalar type is rejected without throwing")
	var invalid_progress := service.try_import_json('{"version": 1, "level": 99}')
	t.assert_equal(invalid_progress[&"status"], SaveServiceScript.LoadStatus.INVALID, "impossible level is rejected")
	var unknown_item := service.try_import_json('{"version": 1, "owned_item_ids": ["forged_item"]}')
	t.assert_equal(unknown_item[&"status"], SaveServiceScript.LoadStatus.INVALID, "unknown item is rejected")
	var unowned_equipment := service.try_import_json('{"version": 1, "equipped": {"melee_weapon": "residual_blade"}}')
	t.assert_equal(unowned_equipment[&"status"], SaveServiceScript.LoadStatus.INVALID, "equipped item must be owned")
	var wrong_slot := service.try_import_json('{"version": 1, "owned_item_ids": ["residual_blade"], "equipped": {"armor": "residual_blade"}}')
	t.assert_equal(wrong_slot[&"status"], SaveServiceScript.LoadStatus.INVALID, "wrong-slot equipment is rejected")
	var forged_seal := service.try_import_json('{"version": 1, "seals": ["forged_seal"]}')
	t.assert_equal(forged_seal[&"status"], SaveServiceScript.LoadStatus.INVALID, "unknown progression seal is rejected")
	var impossible_material := service.try_import_json('{"version": 1, "materials": {"red_yan_core": -1}}')
	t.assert_equal(impossible_material[&"status"], SaveServiceScript.LoadStatus.INVALID, "impossible material count is rejected")


func _test_missing_and_malformed_files_are_distinct_from_loaded_saves(t) -> void:
	var service := _test_service()
	var warnings: Array[String] = []
	service.persisted_load_warning.connect(func(message: String): warnings.append(message))
	_delete_test_file(service.save_path)
	t.assert_equal(service.try_load_game()[&"status"], SaveServiceScript.LoadStatus.NO_SAVE, "missing file does not become a fresh loaded save")
	var file := FileAccess.open(service.save_path, FileAccess.WRITE)
	file.store_string("not json")
	file.close()
	t.assert_equal(service.try_load_game()[&"status"], SaveServiceScript.LoadStatus.INVALID, "malformed file is distinguishable from no save")
	t.assert_equal(warnings.size(), 1, "invalid persisted save emits an interceptable warning")
	_delete_test_file(service.save_path)


func _test_restore_preserves_active_session_until_a_valid_save_loads(t) -> void:
	var state := GameStateScript.new()
	var active := GameSaveScript.new()
	active.level = 7
	state.set_save(active)
	var service := _test_service()
	_delete_test_file(service.save_path)
	var panel := SavePanelScene.instantiate() as SavePanel
	panel.set("_service", service)
	panel.game_state = state
	panel.restore_saved_game()
	t.assert_equal(state.save.level, 7, "missing startup/manual save leaves active session unchanged")
	t.assert_true((panel.get_node("Margin/VBox/Status") as Label).text.contains("保持不变"), "missing save status explains that session is preserved")
	var bad_file := FileAccess.open(service.save_path, FileAccess.WRITE)
	bad_file.store_string('{"level": "wrong"}')
	bad_file.close()
	panel.restore_saved_game()
	t.assert_equal(state.save.level, 7, "malformed startup/manual save leaves active session unchanged")
	t.assert_true((panel.get_node("Margin/VBox/Status") as Label).text.contains("无效"), "invalid save status is shown")
	service.save_game(_save_with_equipment())
	panel.restore_saved_game()
	t.assert_equal(state.save.level, 6, "valid startup/manual save replaces active session")
	_delete_test_file(service.save_path)


func _save_with_equipment() -> GameSave:
	var save := GameSaveScript.new()
	save.level = 6
	save.experience = 50
	save.seals = [&"gate_seal"]
	save.offered_seals = [&"melee_energy_gain", &"control_duration", &"energy_capacity"]
	save.pending_seal_offers = [[&"dodge_invulnerability", &"potion_heal_speed", &"melee_finisher_damage"]]
	save.materials = {&"red_yan_core": 2}
	save.owned_item_ids = [&"residual_blade", &"red_yan_lamp_box", &"residual_moon_robes", &"residual_moon_bell", &"residual_moon_boots"]
	save.equipped = {
		&"melee_weapon": &"residual_blade",
		&"ranged_artifact": &"red_yan_lamp_box",
		&"armor": &"residual_moon_robes",
		&"bell": &"residual_moon_bell",
		&"boots": &"residual_moon_boots",
	}
	return save


func _test_service() -> SaveService:
	var service := SaveServiceScript.new()
	service.save_path = "user://zhenqi_save_test.json"
	return service


func _delete_test_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
