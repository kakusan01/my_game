extends RefCounted

const GameSaveScript = preload("res://domain/game_save.gd")
const SaveServiceScript = preload("res://domain/save_service.gd")


func run(t) -> void:
	_test_json_round_trip_preserves_every_known_slot(t)
	_test_malformed_or_partial_json_uses_safe_defaults(t)
	_test_legacy_weapon_key_migrates_to_melee_weapon(t)
	_test_file_round_trip(t)


func _test_json_round_trip_preserves_every_known_slot(t) -> void:
	var service := SaveServiceScript.new()
	var encoded := service.export_json(_save_with_equipment())
	var restored := service.import_json(encoded)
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
	var migrated := service.import_json('{"version": 0, "equipped": {"weapon": "residual_blade"}}')
	t.assert_equal(migrated.version, GameSaveScript.CURRENT_VERSION, "legacy save migrates to current version")
	t.assert_equal(migrated.equipped[&"melee_weapon"], &"residual_blade", "legacy weapon migrates to melee weapon")


func _test_file_round_trip(t) -> void:
	var service := SaveServiceScript.new()
	var source := _save_with_equipment()
	t.assert_equal(service.save_game(source), OK, "save writes to the user save path")
	var restored := service.load_game()
	t.assert_equal(restored.level, 6, "saved file restores level")
	t.assert_equal(restored.equipped[&"boots"], &"residual_moon_boots", "saved file restores equipment")


func _save_with_equipment() -> GameSave:
	var save := GameSaveScript.new()
	save.level = 6
	save.experience = 150
	save.seals = [&"gate_seal"]
	save.offered_seals = [&"growth_seal"]
	save.pending_seal_offers = [[&"growth_seal", &"vigor_seal"]]
	save.materials = {&"red_yan_core": 2}
	save.owned_item_ids = [&"residual_blade"]
	save.equipped = {
		&"melee_weapon": &"residual_blade",
		&"ranged_artifact": &"red_yan_lamp_box",
		&"armor": &"residual_moon_robes",
		&"bell": &"residual_moon_bell",
		&"boots": &"residual_moon_boots",
	}
	return save
