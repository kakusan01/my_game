class_name SaveService
extends RefCounted

const GameSaveScript = preload("res://domain/game_save.gd")
const ExperienceServiceScript = preload("res://systems/experience_service.gd")

const SAVE_PATH := "user://zhenqi_save.json"
const MAX_MATERIAL_COUNT := 99
const WORLD_SEALS: Array[StringName] = [&"gate_seal", &"moon_seal"]
const ITEM_SLOTS: Dictionary[StringName, int] = {
	&"residual_blade": 0, &"red_yan_lamp_box": 1, &"residual_moon_robes": 2,
	&"residual_moon_bell": 3, &"residual_moon_boots": 4,
}
const MATERIAL_IDS: Array[StringName] = [&"red_yan_core"]

enum LoadStatus { LOADED, NO_SAVE, UNREADABLE, INVALID }

signal persisted_load_warning(message: String)

var save_path := SAVE_PATH


func save_game(save: GameSave) -> Error:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not open save file: %s" % FileAccess.get_open_error())
		return FileAccess.get_open_error()
	file.store_string(export_json(save))
	file.close()
	return OK


func load_game() -> GameSave:
	var result: Dictionary = try_load_game()
	return result[&"save"] if result[&"status"] == LoadStatus.LOADED else GameSaveScript.new()


func try_load_game() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return _result(LoadStatus.NO_SAVE, null, "No saved game exists.")
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return _result(LoadStatus.UNREADABLE, null, "Saved game could not be read.")
	var text := file.get_as_text()
	file.close()
	var result: Dictionary = try_import_json(text)
	if result[&"status"] == LoadStatus.INVALID:
		var message: String = "Saved game is invalid and was not applied: %s" % result[&"message"]
		push_warning(message)
		persisted_load_warning.emit(message)
	return result


func export_json(save: GameSave) -> String:
	var source: GameSave = save if save != null else GameSaveScript.new()
	var equipped: Dictionary = {}
	for slot_id in GameSaveScript.EQUIPMENT_SLOTS:
		equipped[String(slot_id)] = String(source.equipped.get(slot_id, &""))
	return JSON.stringify({
		"version": GameSaveScript.CURRENT_VERSION, "level": source.level, "experience": source.experience,
		"seals": _string_array(source.seals), "offered_seals": _string_array(source.offered_seals),
		"pending_seal_offers": _nested_string_arrays(source.pending_seal_offers),
		"materials": _string_int_dictionary(source.materials), "owned_item_ids": _string_array(source.owned_item_ids),
		"equipped": equipped,
	})


func import_json(text: String) -> GameSave:
	var result: Dictionary = try_import_json(text)
	if result[&"status"] != LoadStatus.LOADED:
		push_warning("Invalid save data; starting a new game")
		return GameSaveScript.new()
	return result[&"save"]


func try_import_json(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return _result(LoadStatus.INVALID, null, "Save data is not a JSON object.")
	var data: Dictionary = json.data
	var error: String = _validate_and_migrate(data)
	if not error.is_empty():
		return _result(LoadStatus.INVALID, null, error)
	return _result(LoadStatus.LOADED, _from_valid_dictionary(data), "Save loaded.")


func _validate_and_migrate(data: Dictionary) -> String:
	var version_value: Variant = data.get("version", 0)
	if not _is_int(version_value): return "Save version must be an integer."
	var version: int = version_value
	if version < 0 or version > GameSaveScript.CURRENT_VERSION: return "Save version is unsupported."
	if version < GameSaveScript.CURRENT_VERSION: _migrate_legacy_equipment(data)
	if not _validate_scalar(data, "level", 1, ExperienceServiceScript.LEVEL_CAP): return "Level is invalid."
	if not _validate_scalar(data, "experience", 0, ExperienceServiceScript.EXPERIENCE_PER_LEVEL - 1): return "Experience is invalid."
	var level: int = int(data.get("level", 1))
	if level == ExperienceServiceScript.LEVEL_CAP and int(data.get("experience", 0)) != 0: return "Level-cap saves cannot contain experience."
	var raw_selected: Variant = data.get("seals", [])
	var raw_offered: Variant = data.get("offered_seals", [])
	var raw_pending: Variant = data.get("pending_seal_offers", [])
	var selected := _read_known_seals(raw_selected, true)
	var offered := _read_known_seals(raw_offered, false)
	var pending := _read_pending_offers(raw_pending)
	if (not (raw_selected is Array)) or (not raw_selected.is_empty() and selected.is_empty()): return "Selected seals are invalid."
	if (not (raw_offered is Array)) or (not raw_offered.is_empty() and offered.is_empty()): return "Offered seals are invalid."
	if (not (raw_pending is Array)) or (not raw_pending.is_empty() and pending.is_empty()): return "Pending seal offers are invalid."
	if not _validate_progression(level, selected, offered, pending): return "Seal progression is impossible."
	if not _validate_materials(data.get("materials", {})): return "Materials are invalid."
	if not _validate_owned_items(data.get("owned_item_ids", [])): return "Owned items are invalid."
	if not _validate_equipment(data.get("equipped", {}), data.get("owned_item_ids", [])): return "Equipment is invalid."
	return ""


func _validate_scalar(data: Dictionary, key: String, minimum: int, maximum: int) -> bool:
	if not data.has(key): return true
	var value: Variant = data[key]
	return _is_int(value) and value >= minimum and value <= maximum


func _read_known_seals(values: Variant, allow_world_seals: bool) -> Array[StringName]:
	var result: Array[StringName] = []
	if not (values is Array): return result
	for value in values:
		if not (value is String or value is StringName): return []
		var seal_id := StringName(value)
		if result.has(seal_id) or not _is_known_seal(seal_id, allow_world_seals): return []
		result.append(seal_id)
	return result


func _read_pending_offers(values: Variant) -> Array[Array]:
	var result: Array[Array] = []
	if not (values is Array): return result
	for offer in values:
		var parsed_offer := _read_known_seals(offer, false)
		if parsed_offer.size() != 3: return []
		result.append(parsed_offer)
	return result


func _validate_progression(level: int, selected: Array[StringName], offered: Array[StringName], pending: Array[Array]) -> bool:
	var milestones := 0
	for milestone in ExperienceServiceScript.SEAL_LEVELS:
		if level >= milestone: milestones += 1
	var selected_count := 0
	var seen: Dictionary[StringName, bool] = {}
	for seal_id in selected:
		if ExperienceServiceScript.SEAL_POOL.has(seal_id): selected_count += 1
		seen[seal_id] = true
	if not offered.is_empty() and offered.size() != 3: return false
	for seal_id in offered:
		if seen.has(seal_id): return false
		seen[seal_id] = true
	for offer in pending:
		for seal_id in offer:
			if seen.has(seal_id): return false
			seen[seal_id] = true
	if selected_count > milestones: return false
	var active_batches := pending.size() + (1 if not offered.is_empty() else 0)
	return selected_count + active_batches <= milestones


func _validate_materials(values: Variant) -> bool:
	if not (values is Dictionary): return false
	for key in values:
		if not (key is String or key is StringName) or not MATERIAL_IDS.has(StringName(key)): return false
		var count: Variant = values[key]
		if not _is_int(count) or count < 0 or count > MAX_MATERIAL_COUNT: return false
	return true


func _validate_owned_items(values: Variant) -> bool:
	if not (values is Array): return false
	var seen: Dictionary[StringName, bool] = {}
	for value in values:
		if not (value is String or value is StringName): return false
		var item_id := StringName(value)
		if seen.has(item_id) or not ITEM_SLOTS.has(item_id): return false
		seen[item_id] = true
	return true


func _validate_equipment(values: Variant, owned_values: Variant) -> bool:
	if not (values is Dictionary): return false
	var owned: Array[StringName] = _to_string_names(owned_values)
	for raw_slot in values:
		var slot_id := StringName(raw_slot)
		if not GameSaveScript.EQUIPMENT_SLOTS.has(slot_id): return false
		var item_value: Variant = values[raw_slot]
		if not (item_value is String or item_value is StringName): return false
		var item_id := StringName(item_value)
		if item_id == &"": continue
		if not owned.has(item_id) or not ITEM_SLOTS.has(item_id): return false
		if ITEM_SLOTS[item_id] != GameSaveScript.EQUIPMENT_SLOTS.find(slot_id): return false
	return true


func _is_known_seal(seal_id: StringName, allow_world_seals: bool) -> bool:
	return ExperienceServiceScript.SEAL_POOL.has(seal_id) or (allow_world_seals and WORLD_SEALS.has(seal_id))


func _from_valid_dictionary(data: Dictionary) -> GameSave:
	var save := GameSaveScript.new()
	save.version = GameSaveScript.CURRENT_VERSION
	save.level = int(data.get("level", save.level))
	save.experience = int(data.get("experience", save.experience))
	save.seals = _to_string_names(data.get("seals", []))
	save.offered_seals = _to_string_names(data.get("offered_seals", []))
	save.pending_seal_offers = _to_nested_string_names(data.get("pending_seal_offers", []))
	save.materials = _to_materials(data.get("materials", {}))
	save.owned_item_ids = _to_string_names(data.get("owned_item_ids", []))
	var raw_equipped: Dictionary = data.get("equipped", {})
	for slot_id in GameSaveScript.EQUIPMENT_SLOTS:
		if raw_equipped.has(String(slot_id)): save.equipped[slot_id] = StringName(raw_equipped[String(slot_id)])
	return save


func _migrate_legacy_equipment(data: Dictionary) -> void:
	var equipped: Variant = data.get("equipped", {})
	if equipped is Dictionary and not equipped.has("melee_weapon") and equipped.has("weapon"):
		equipped["melee_weapon"] = equipped["weapon"]
		equipped.erase("weapon")
		data["equipped"] = equipped


func _result(status: int, save: GameSave, message: String) -> Dictionary:
	return {&"status": status, &"save": save, &"message": message}


func _is_int(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or (typeof(value) == TYPE_FLOAT and is_equal_approx(value, floor(value)))


func _string_array(values: Array) -> Array[String]:
	var result: Array[String] = []
	for value in values: result.append(String(value))
	return result


func _nested_string_arrays(values: Array) -> Array:
	var result: Array = []
	for value in values:
		if value is Array: result.append(_string_array(value))
	return result


func _string_int_dictionary(values: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key in values: result[String(key)] = int(values[key])
	return result


func _to_string_names(values: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	if values is Array:
		for value in values:
			if value is String or value is StringName: result.append(StringName(value))
	return result


func _to_nested_string_names(values: Variant) -> Array[Array]:
	var result: Array[Array] = []
	if values is Array:
		for value in values:
			if value is Array: result.append(_to_string_names(value))
	return result


func _to_materials(values: Variant) -> Dictionary[StringName, int]:
	var result: Dictionary[StringName, int] = {}
	if values is Dictionary:
		for key in values: result[StringName(key)] = int(values[key])
	return result
