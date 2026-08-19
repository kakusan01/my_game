extends RefCounted

const AbilityDataScript = preload("res://domain/ability_data.gd")
const ItemDataScript = preload("res://domain/item_data.gd")
const GameSaveScript = preload("res://domain/game_save.gd")

func run(t) -> void:
    var nail = AbilityDataScript.new()
    nail.form = AbilityDataScript.Form.RANGED
    nail.energy_cost = 3
    t.assert_equal(nail.energy_cost, 3, "ranged skill has an energy cost")
    t.assert_true(ItemDataScript.Rarity.PURPLE > ItemDataScript.Rarity.BLUE, "rarities are ordered")

    var save = GameSaveScript.new()
    t.assert_equal(save.level, 1, "new saves start at level one")
    t.assert_equal(save.equipped.size(), 5, "new saves track five equipment slots")

    var melee_q = load("res://data/abilities/melee_q.tres")
    var ranged_r = load("res://data/abilities/ranged_r.tres")
    t.assert_equal(melee_q.id, &"回风斩", "melee Q resource has a stable ID")
    t.assert_equal(melee_q.form, AbilityDataScript.Form.MELEE, "melee Q uses melee form")
    t.assert_equal(ranged_r.id, &"雷火印", "ranged R resource has a stable ID")
    t.assert_equal(ranged_r.form, AbilityDataScript.Form.RANGED, "ranged R uses ranged form")
