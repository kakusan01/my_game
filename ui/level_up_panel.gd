class_name LevelUpPanel
extends PanelContainer

signal seal_selected(seal_id: StringName)

var offered_seals: Array[StringName] = []
var _save: GameSave


func refresh(save: GameSave, offers: Array[StringName] = []) -> void:
	_save = save
	if not offers.is_empty():
		offered_seals = offers.duplicate()
	else:
		offered_seals.clear()
	visible = not offered_seals.is_empty()
	_update_view()


func present_offers(offers: Array[StringName], save: GameSave) -> void:
	refresh(save, offers)


func present_from_game_state(offers: Array[StringName]) -> void:
	var state := _game_state()
	if state != null:
		present_offers(offers, state.get("save") as GameSave)


func choose_seal(seal_id: StringName) -> bool:
	if _save == null or not offered_seals.has(seal_id) or _save.seals.has(seal_id):
		return false
	_save.seals.append(seal_id)
	offered_seals.clear()
	seal_selected.emit(seal_id)
	var state := _game_state()
	if state != null:
		state.call("set_save", _save)
	else:
		refresh(_save)
	return true


func _update_view() -> void:
	var choices := get_node_or_null("Margin/VBox/Choices") as VBoxContainer
	if choices == null:
		return
	for child in choices.get_children():
		child.queue_free()
	for seal_id in offered_seals:
		var choice := Button.new()
		choice.name = str(seal_id)
		choice.text = str(seal_id)
		choice.pressed.connect(choose_seal.bind(seal_id))
		choices.add_child(choice)


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/GameState")
