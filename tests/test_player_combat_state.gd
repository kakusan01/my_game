extends RefCounted

const AbilityDataScript = preload("res://domain/ability_data.gd")
const PlayerCombatStateScript = preload("res://domain/player_combat_state.gd")


func run(t) -> void:
    var state = PlayerCombatStateScript.new()
    state.energy = 5
    state.switch_form()
    t.assert_equal(state.form, AbilityDataScript.Form.RANGED, "switch enters ranged form")

    var ranged_q = AbilityDataScript.new()
    ranged_q.id = &"ranged_q"
    ranged_q.form = AbilityDataScript.Form.RANGED
    ranged_q.energy_cost = 3
    t.assert_true(state.try_cast(ranged_q, 1.0), "sufficient energy casts ranged skill")
    t.assert_equal(state.energy, 2, "ranged cast spends energy")

    state.switch_form()
    state.on_melee_effective_hit(2.0)
    t.assert_equal(state.energy, 3, "melee hit restores one energy")

    var melee_q = AbilityDataScript.new()
    melee_q.id = &"melee_q"
    melee_q.form = AbilityDataScript.Form.MELEE
    melee_q.cooldown_seconds = 5.0
    t.assert_true(state.try_cast(melee_q, 3.0), "melee ability casts in melee form")
    state.switch_form()
    state.switch_form()
    t.assert_true(not state.try_cast(melee_q, 4.0), "form switching preserves cooldowns")

    state.switch_form()
    var expensive_ranged = AbilityDataScript.new()
    expensive_ranged.id = &"expensive_ranged"
    expensive_ranged.form = AbilityDataScript.Form.RANGED
    expensive_ranged.energy_cost = 4
    t.assert_true(not state.try_cast(expensive_ranged, 5.0), "insufficient energy rejects ranged cast")

    state.energy = 9
    state.switch_form()
    state.on_melee_effective_hit(6.0)
    t.assert_equal(state.energy, 9, "melee energy restoration respects cap")
