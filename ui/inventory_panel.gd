class_name InventoryPanel
extends PanelContainer

const GameSaveScript = preload("res://domain/game_save.gd")
const EquipmentServiceScript = preload("res://domain/equipment_service.gd")
const ItemDataScript = preload("res://domain/item_data.gd")

signal equipment_changed

const SLOT_NAMES: Dictionary[StringName, String] = {
	&"melee_weapon": "近战武器",
	&"ranged_artifact": "远程法器",
	&"armor": "护甲",
	&"bell": "铃铛",
	&"boots": "靴子",
}
const ITEM_CATALOG: Dictionary[StringName, String] = {
	&"residual_blade": "res://data/items/residual_blade.tres",
	&"red_yan_lamp_box": "res://data/items/red_yan_lamp_box.tres",
	&"residual_moon_robes": "res://data/items/residual_moon_robes.tres",
	&"residual_moon_bell": "res://data/items/residual_moon_bell.tres",
	&"residual_moon_boots": "res://data/items/residual_moon_boots.tres",
	&"white_warding_robes": "res://data/items/white_warding_robes.tres",
	&"white_soul_bell": "res://data/items/white_soul_bell.tres",
	&"white_cloud_boots": "res://data/items/white_cloud_boots.tres",
}

var set_effect_text := ""
var level_text := ""
var material_text := ""
var equipment_text: Dictionary[StringName, String] = {}
var calculated_stats: Dictionary[StringName, float] = {}
var _save: GameSave
var _equipment_service := EquipmentServiceScript.new()
var _game_state_override: Node


func _ready() -> void:
	var state := _game_state()
	if state != null:
		state.connect("save_changed", _on_save_changed)
		var save := state.get("save") as GameSave
		if save != null:
			refresh(save)
	_update_view()


func refresh(save: GameSave) -> void:
	_save = save
	if save == null:
		set_effect_text = ""
		level_text = ""
		material_text = ""
		equipment_text.clear()
		calculated_stats.clear()
		_update_view()
		return

	level_text = "等级 %d  经验 %d" % [save.level, save.experience]
	material_text = _materials_to_text(save.materials)
	equipment_text.clear()
	var equipped_items: Array[ItemData] = []
	for slot_id in GameSaveScript.EQUIPMENT_SLOTS:
		var item := _item_for_id(save.equipped.get(slot_id, &""))
		equipment_text[slot_id] = _slot_text(slot_id, item)
		if item != null:
			equipped_items.append(item)
	calculated_stats = _equipment_service.calculate(equipped_items)
	set_effect_text = _set_effects_to_text(equipped_items)
	_update_view()


func bind_game_state(state: Node) -> void:
	_game_state_override = state
	if state != null and not state.is_connected("save_changed", _on_save_changed):
		state.connect("save_changed", _on_save_changed)


func equip_item(slot_id: StringName, item_id: StringName) -> bool:
	if _save == null or not GameSaveScript.EQUIPMENT_SLOTS.has(slot_id):
		return false
	var item := _item_for_id(item_id)
	if item == null or item.slot != GameSaveScript.EQUIPMENT_SLOTS.find(slot_id):
		return false
	if not _save.owned_item_ids.has(item_id):
		return false
	_save.equipped[slot_id] = item_id
	_publish_save()
	return true


func unequip_item(slot_id: StringName) -> bool:
	if _save == null or not GameSaveScript.EQUIPMENT_SLOTS.has(slot_id):
		return false
	_save.equipped[slot_id] = &""
	_publish_save()
	return true


func _publish_save() -> void:
	var state := _game_state()
	if state != null:
		state.call("set_save", _save)
	else:
		refresh(_save)
	equipment_changed.emit()


func _on_save_changed(_initialize_player_health := false) -> void:
	var state := _game_state()
	if state != null:
		refresh(state.get("save") as GameSave)


func _game_state() -> Node:
	if _game_state_override != null:
		return _game_state_override
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/GameState")


func _item_for_id(item_id: StringName) -> ItemData:
	if item_id.is_empty() or not ITEM_CATALOG.has(item_id):
		return null
	return load(ITEM_CATALOG[item_id]) as ItemData


func _slot_text(slot_id: StringName, item: ItemData) -> String:
	if item == null:
		return "%s：未装备" % SLOT_NAMES[slot_id]
	return "%s：%s [%s]  %s" % [SLOT_NAMES[slot_id], item.id, _rarity_name(item.rarity), _stats_to_text(item.stats)]


func _set_effects_to_text(items: Array[ItemData]) -> String:
	var counts: Dictionary[StringName, int] = {}
	for item in items:
		if item.rarity >= ItemData.Rarity.PURPLE and not item.set_id.is_empty():
			counts[item.set_id] = counts.get(item.set_id, 0) + 1
	var lines: Array[String] = []
	for definition in _equipment_service.SETS:
		var count: int = counts.get(definition.set_id, 0)
		if count == 0:
			continue
		lines.append("%s %d件" % [definition.set_id, count])
		for threshold in definition.threshold_effects:
			if count >= threshold:
				lines.append("  %d件：%s" % [threshold, _stats_to_text(definition.threshold_effects[threshold])])
	return "\n".join(lines)


func _materials_to_text(materials: Dictionary[StringName, int]) -> String:
	var lines: Array[String] = []
	for material_id in materials:
		lines.append("%s × %d" % [material_id, materials[material_id]])
	return "材料：" + ("、".join(lines) if not lines.is_empty() else "无")


func _stats_to_text(stats: Dictionary) -> String:
	var lines: Array[String] = []
	for stat_id in stats:
		var value: float = stats[stat_id]
		var rendered := str(roundi(value * 100.0)) + "%" if absf(value) < 1.0 else str(value)
		lines.append("%s +%s" % [stat_id, rendered])
	return "、".join(lines)


func _rarity_name(rarity: ItemData.Rarity) -> String:
	return ["白", "绿", "蓝", "紫", "橙"][rarity]


func _update_view() -> void:
	var level_label := get_node_or_null("Margin/VBox/Level") as Label
	if level_label != null:
		level_label.text = level_text
	var materials_label := get_node_or_null("Margin/VBox/Materials") as Label
	if materials_label != null:
		materials_label.text = material_text
	var slots_label := get_node_or_null("Margin/VBox/Slots") as Label
	if slots_label != null:
		var lines: Array[String] = []
		for slot_id in GameSaveScript.EQUIPMENT_SLOTS:
			lines.append(equipment_text.get(slot_id, "%s：未装备" % SLOT_NAMES[slot_id]))
		slots_label.text = "\n".join(lines)
	var set_label := get_node_or_null("Margin/VBox/SetEffects") as Label
	if set_label != null:
		set_label.text = set_effect_text
	_update_equipment_controls()


func _update_equipment_controls() -> void:
	var controls := get_node_or_null("Margin/VBox/EquipmentControls") as VBoxContainer
	if controls == null:
		return
	for child in controls.get_children():
		child.queue_free()
	if _save == null:
		return
	for slot_id in GameSaveScript.EQUIPMENT_SLOTS:
		var row := HBoxContainer.new()
		var title := Label.new()
		title.text = SLOT_NAMES[slot_id]
		row.add_child(title)
		for item_id in _save.owned_item_ids:
			var item := _item_for_id(item_id)
			if item != null and item.slot == GameSaveScript.EQUIPMENT_SLOTS.find(slot_id):
				var equip_button := Button.new()
				equip_button.text = "装备 %s" % item.id
				equip_button.disabled = _save.equipped.get(slot_id, &"") == item_id
				equip_button.pressed.connect(equip_item.bind(slot_id, item_id))
				row.add_child(equip_button)
		var unequip_button := Button.new()
		unequip_button.text = "卸下"
		unequip_button.disabled = StringName(_save.equipped.get(slot_id, &"")).is_empty()
		unequip_button.pressed.connect(unequip_item.bind(slot_id))
		row.add_child(unequip_button)
		controls.add_child(row)
