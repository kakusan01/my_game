class_name PlayerCombatState
extends RefCounted

const AbilityDataScript = preload("res://domain/ability_data.gd")

signal form_changed(form: AbilityData.Form)

var form := AbilityData.Form.MELEE
var energy := 0
var energy_cap := 9
var cooldown_ends: Dictionary[StringName, float] = {}


func switch_form() -> void:
    form = AbilityData.Form.RANGED if form == AbilityData.Form.MELEE else AbilityData.Form.MELEE
    form_changed.emit(form)


func try_cast(ability: AbilityData, now_seconds: float) -> bool:
    if ability.form != form:
        return false
    if cooldown_ends.get(ability.id, 0.0) > now_seconds:
        return false
    if ability.form == AbilityData.Form.RANGED and energy < ability.energy_cost:
        return false

    if ability.form == AbilityData.Form.RANGED:
        energy -= ability.energy_cost
    cooldown_ends[ability.id] = now_seconds + ability.cooldown_seconds
    return true


func on_melee_effective_hit(_now_seconds: float) -> void:
    gain_energy(1)


func gain_energy(amount: int) -> void:
    energy = mini(energy + maxi(0, amount), energy_cap)
