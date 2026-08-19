extends RefCounted

const GameSaveScript = preload("res://domain/game_save.gd")
const InventoryPanelScript = preload("res://ui/inventory_panel.gd")
const AltarPanelScript = preload("res://ui/altar_panel.gd")
const LevelUpPanelScript = preload("res://ui/level_up_panel.gd")
const ExperienceServiceScript = preload("res://systems/experience_service.gd")
const GameStateScript = preload("res://autoload/game_state.gd")
const PlayerScript = preload("res://actors/player/player.gd")
const HudScript = preload("res://ui/hud.gd")


func run(t) -> void:
	var save := _save_with_three_residual_items()
	var inventory := InventoryPanelScript.new()
	inventory.refresh(save)
	t.assert_true(inventory.set_effect_text.contains("15%"), "active three-piece bonus is shown")
	t.assert_true(inventory.equip_item(&"melee_weapon", &"residual_blade"), "owned slot-compatible item equips")
	t.assert_equal(inventory.calculated_stats.get(&"attack", 0.0), 12.0, "equip immediately recalculates direct stats")
	t.assert_true(not inventory.equip_item(&"armor", &"residual_blade"), "wrong equipment slot is rejected")
	_test_interactive_inventory_controls(t, save)

	var altar := AltarPanelScript.new()
	altar.refresh(save)
	t.assert_true(not altar.can_craft, "altar disables craft while material is insufficient")
	save.materials[&"red_yan_core"] = 2
	altar.refresh(save)
	t.assert_true(altar.request_craft(), "altar crafts when lamp boxes are sufficient")
	t.assert_true(save.owned_item_ids.has(&"residual_blade"), "crafted blade enters inventory")

	var level_panel := LevelUpPanelScript.new()
	var offers := ExperienceServiceScript.new().grant(save, 200)
	level_panel.present_offers(offers, save)
	t.assert_equal(level_panel.offered_seals.size(), 3, "level three shows exactly three seal choices")
	t.assert_true(level_panel.choose_seal(offers[0]), "shown seal can be selected")
	t.assert_equal(level_panel.offered_seals.size(), 0, "panel delegates persistence to the level director")
	_test_interactive_seal_choices(t, save)
	_test_gameplay_stat_propagation(t, save)


func _test_interactive_inventory_controls(t, save: GameSave) -> void:
	var panel := InventoryPanelScript.new()
	_add_panel_vbox(panel)
	panel.refresh(save)
	var controls := panel.get_node("Margin/VBox/EquipmentControls") as VBoxContainer
	t.assert_equal(controls.get_child_count(), 5, "inventory renders controls for all five slots")
	var melee_row := controls.get_child(0) as HBoxContainer
	t.assert_true(melee_row.get_child_count() >= 3, "owned slot item has equip and unequip controls")


func _test_interactive_seal_choices(t, save: GameSave) -> void:
	var service := ExperienceServiceScript.new()
	var offer_save := GameSaveScript.new()
	var offers := service.grant(offer_save, 200)
	var panel := LevelUpPanelScript.new()
	_add_panel_vbox(panel)
	var choices_node := VBoxContainer.new()
	choices_node.name = "Choices"
	panel.get_node("Margin/VBox").add_child(choices_node)
	panel.present_offers(offers, offer_save)
	var choices := panel.get_node("Margin/VBox/Choices") as VBoxContainer
	t.assert_equal(choices.get_child_count(), 3, "level-up panel renders three clickable seal buttons")
	var first_choice := choices.get_child(0) as Button
	first_choice.pressed.emit()
	t.assert_equal(panel.offered_seals.size(), 0, "seal button forwards a selection and closes its choices")


func _test_gameplay_stat_propagation(t, save: GameSave) -> void:
	var state := GameStateScript.new()
	var hud := HudScript.new()
	hud.bind_game_state(state)
	state.set_save(save)
	var inventory := InventoryPanelScript.new()
	inventory.bind_game_state(state)
	inventory.refresh(save)
	inventory.unequip_item(&"melee_weapon")
	t.assert_true(not hud.applied_stats_text.contains("attack"), "HUD updates immediately after unequip through GameState signal")
	inventory.equip_item(&"melee_weapon", &"residual_blade")
	t.assert_equal(state.equipment_stats.get(&"attack", 0.0), 12.0, "GameState publishes equipped attack stats")
	t.assert_true(hud.applied_stats_text.contains("attack +12"), "HUD updates immediately after equip through GameState signal")
	var player := PlayerScript.new()
	player.apply_equipment_stats(state.equipment_stats)
	t.assert_equal(player.basic_attack_damage, 22.0, "player attack refreshes immediately from published equipment stats")


func _add_panel_vbox(panel: PanelContainer) -> void:
	var margin := MarginContainer.new()
	margin.name = "Margin"
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	margin.add_child(vbox)
	var controls := VBoxContainer.new()
	controls.name = "EquipmentControls"
	vbox.add_child(controls)


func _save_with_three_residual_items() -> GameSave:
	var save := GameSaveScript.new()
	save.owned_item_ids = [&"residual_blade", &"residual_moon_robes", &"residual_moon_bell", &"residual_moon_boots"]
	save.equipped[&"armor"] = &"residual_moon_robes"
	save.equipped[&"bell"] = &"residual_moon_bell"
	save.equipped[&"boots"] = &"residual_moon_boots"
	save.materials[&"red_yan_core"] = 1
	return save
