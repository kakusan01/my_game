extends Node

const GameSave = preload("res://domain/game_save.gd")
const EquipmentService = preload("res://domain/equipment_service.gd")
const ItemData = preload("res://domain/item_data.gd")

signal save_changed(initialize_player_health: bool)
signal equipment_stats_changed(stats: Dictionary[StringName, float])

var save: GameSave
var equipment_stats: Dictionary[StringName, float] = {}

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

var _equipment_service := EquipmentService.new()


func set_save(next_save: GameSave, initialize_player_health := false) -> void:
    save = next_save
    equipment_stats = _calculate_equipment_stats(save)
    save_changed.emit(initialize_player_health)
    equipment_stats_changed.emit(equipment_stats)


func _calculate_equipment_stats(current_save: GameSave) -> Dictionary[StringName, float]:
    if current_save == null:
        return {}
    var equipped_items: Array[ItemData] = []
    for slot_id in GameSave.EQUIPMENT_SLOTS:
        var item_id: StringName = current_save.equipped.get(slot_id, &"")
        if ITEM_CATALOG.has(item_id):
            var item := load(ITEM_CATALOG[item_id]) as ItemData
            if item != null:
                equipped_items.append(item)
    return _equipment_service.calculate(equipped_items)
