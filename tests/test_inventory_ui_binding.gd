extends RefCounted

const GameSaveScript = preload("res://domain/game_save.gd")
const InventoryPanelScript = preload("res://ui/inventory_panel.gd")
const AltarPanelScript = preload("res://ui/altar_panel.gd")
const LevelUpPanelScript = preload("res://ui/level_up_panel.gd")
const ExperienceServiceScript = preload("res://systems/experience_service.gd")


func run(t) -> void:
	var save := _save_with_three_residual_items()
	var inventory := InventoryPanelScript.new()
	inventory.refresh(save)
	t.assert_true(inventory.set_effect_text.contains("15%"), "active three-piece bonus is shown")
	t.assert_true(inventory.equip_item(&"melee_weapon", &"residual_blade"), "owned slot-compatible item equips")
	t.assert_true(not inventory.equip_item(&"armor", &"residual_blade"), "wrong equipment slot is rejected")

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
	t.assert_true(save.seals.has(offers[0]), "selected seal persists in the save")


func _save_with_three_residual_items() -> GameSave:
	var save := GameSaveScript.new()
	save.owned_item_ids = [&"residual_blade", &"residual_moon_robes", &"residual_moon_bell", &"residual_moon_boots"]
	save.equipped[&"armor"] = &"residual_moon_robes"
	save.equipped[&"bell"] = &"residual_moon_bell"
	save.equipped[&"boots"] = &"residual_moon_boots"
	save.materials[&"red_yan_core"] = 1
	return save
