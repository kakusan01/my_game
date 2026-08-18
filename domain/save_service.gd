class_name SaveService
extends RefCounted

const GameSaveScript = preload("res://domain/game_save.gd")

const SAVE_PATH := "user://zhenqi_save.json"


func save_game(save: GameSave) -> Error:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not open save file: %s" % FileAccess.get_open_error())
		return FileAccess.get_open_error()
	file.store_string(export_json(save))
	return OK


func load_game() -> GameSave:
	if not FileAccess.file_exists(SAVE_PATH):
		return GameSaveScript.new()
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("Could not open saved game: %s" % FileAccess.get_open_error())
		return GameSaveScript.new()
	return import_json(file.get_as_text())


func export_json(save: GameSave) -> String:
	var source: GameSave = save if save != null else GameSaveScript.new()
	var equipped: Dictionary = {}
	for slot_id in GameSaveScript.EQUIPMENT_SLOTS:
		equipped[String(slot_id)] = String(source.equipped.get(slot_id, &""))
	return JSON.stringify({
		"version": GameSaveScript.CURRENT_VERSION,
		"level": source.level,
		"experience": source.experience,
		"seals": _string_array(source.seals),
		"offered_seals": _string_array(source.offered_seals),
		"pending_seal_offers": _nested_string_arrays(source.pending_seal_offers),
		"materials": _string_int_dictionary(source.materials),
		"owned_item_ids": _string_array(source.owned_item_ids),
		"equipped": equipped,
	})


func import_json(text: String) -> GameSave:
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_warning("Malformed save data; starting a new game")
		return GameSaveScript.new()
	return _from_dictionary(parsed)


func _from_dictionary(data: Dictionary) -> GameSave:
	var migrated: Dictionary = data.duplicate(true)
	var version := int(migrated.get("version", 0))
	if version < GameSaveScript.CURRENT_VERSION:
		_migrate_legacy_equipment(migrated)
	var save := GameSaveScript.new()
	save.version = GameSaveScript.CURRENT_VERSION
	save.level = max(1, int(migrated.get("level", save.level)))
	save.experience = max(0, int(migrated.get("experience", save.experience)))
	save.seals = _to_string_names(migrated.get("seals", []))
	save.offered_seals = _to_string_names(migrated.get("offered_seals", []))
	save.pending_seal_offers = _to_nested_string_names(migrated.get("pending_seal_offers", []))
	save.materials = _to_materials(migrated.get("materials", {}))
	save.owned_item_ids = _to_string_names(migrated.get("owned_item_ids", []))
	var raw_equipped: Variant = migrated.get("equipped", {})
	if raw_equipped is Dictionary:
		for slot_id in GameSaveScript.EQUIPMENT_SLOTS:
			var item_id: Variant = raw_equipped.get(String(slot_id), raw_equipped.get(slot_id, ""))
			if item_id is String or item_id is StringName:
				save.equipped[slot_id] = StringName(item_id)
	return save


func _migrate_legacy_equipment(data: Dictionary) -> void:
	var equipped: Variant = data.get("equipped", {})
	if equipped is Dictionary and not equipped.has("melee_weapon") and equipped.has("weapon"):
		equipped["melee_weapon"] = equipped["weapon"]
	data["equipped"] = equipped


func _string_array(values: Array) -> Array[String]:
	var result: Array[String] = []
	for value in values:
		result.append(String(value))
	return result


func _nested_string_arrays(values: Array) -> Array:
	var result: Array = []
	for value in values:
		if value is Array:
			result.append(_string_array(value))
	return result


func _string_int_dictionary(values: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key in values:
		result[String(key)] = int(values[key])
	return result


func _to_string_names(values: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	if values is Array:
		for value in values:
			if value is String or value is StringName:
				result.append(StringName(value))
	return result


func _to_nested_string_names(values: Variant) -> Array[Array]:
	var result: Array[Array] = []
	if values is Array:
		for value in values:
			if value is Array:
				result.append(_to_string_names(value))
	return result


func _to_materials(values: Variant) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	if values is Dictionary:
		for key in values:
			if (key is String or key is StringName) and (values[key] is int or values[key] is float):
				result[StringName(key)] = max(0, int(values[key]))
	return result
