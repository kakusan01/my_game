class_name AltarPanel
extends PanelContainer

const RecipeDataScript = preload("res://domain/recipe_data.gd")
const EquipmentServiceScript = preload("res://domain/equipment_service.gd")

signal craft_requested(recipe_id: StringName)

@export var recipe: RecipeData = preload("res://data/recipes/residual_moon_blade.tres")
var can_craft := false
var requirement_text := ""
var _save: GameSave
var _equipment_service := EquipmentServiceScript.new()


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
	var owned: int = 0 if save == null else save.materials.get(&"red_yan_core", 0)
	var required: int = 0 if recipe == null else recipe.required_materials.get(&"red_yan_core", 0)
	requirement_text = "赤魇核心 %d / %d" % [owned, required]
	can_craft = save != null and _equipment_service.can_craft(recipe, save.materials)
	_update_view()


func request_craft() -> bool:
	if _save == null or not can_craft:
		return false
	var crafted := _equipment_service.craft(recipe, _save.materials)
	if crafted == null:
		return false
	if not _save.owned_item_ids.has(crafted.id):
		_save.owned_item_ids.append(crafted.id)
	craft_requested.emit(recipe.id)
	var state := _game_state()
	if state != null:
		state.call("set_save", _save)
	else:
		refresh(_save)
	return true


func _on_save_changed(_initialize_player_health := false) -> void:
	var state := _game_state()
	if state != null:
		refresh(state.get("save") as GameSave)


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/GameState")


func _update_view() -> void:
	var requirement_label := get_node_or_null("Margin/VBox/Requirement") as Label
	if requirement_label != null:
		requirement_label.text = requirement_text
	var craft_button := get_node_or_null("Margin/VBox/Craft") as Button
	if craft_button != null:
		craft_button.disabled = not can_craft
