extends RefCounted

const AbilityDataScript = preload("res://domain/ability_data.gd")
const PlayerCombatStateScript = preload("res://domain/player_combat_state.gd")
const HudScript = preload("res://ui/hud.gd")


func run(t) -> void:
	var hud := HudScript.new()
	var state := PlayerCombatStateScript.new()
	hud.bind_combat_state(state)
	state.switch_form()
	t.assert_equal(hud.current_form, AbilityDataScript.Form.RANGED, "HUD switches with combat form")
	t.assert_equal(hud.visible_ability_ids, PackedStringArray(["镇魂钉", "缚灵符", "雷火印"]), "HUD exposes ranged QER")
	hud.free()
