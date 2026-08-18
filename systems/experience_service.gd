class_name ExperienceService
extends RefCounted

const LEVEL_CAP := 10
const EXPERIENCE_PER_LEVEL := 100
const SEAL_LEVELS: Array[int] = [3, 6, 9]
const SEAL_POOL: Array[StringName] = [
    &"melee_energy_gain",
    &"control_duration",
    &"energy_capacity",
    &"dodge_invulnerability",
    &"potion_heal_speed",
    &"melee_finisher_damage",
    &"ranged_critical_chance",
    &"potion_charge_capacity",
    &"parry_recovery_speed",
]


func grant(save: GameSave, amount: int) -> Array[StringName]:
    if amount <= 0 or save.level >= LEVEL_CAP:
        return []

    save.experience += amount
    var offers: Array[StringName] = []
    while save.experience >= EXPERIENCE_PER_LEVEL and save.level < LEVEL_CAP:
        save.experience -= EXPERIENCE_PER_LEVEL
        save.level += 1
        if SEAL_LEVELS.has(save.level):
            offers = _available_seals(save)

    if save.level >= LEVEL_CAP:
        save.experience = 0
    return offers


func _available_seals(save: GameSave) -> Array[StringName]:
    var offers: Array[StringName] = []
    for seal_id in SEAL_POOL:
        if not save.seals.has(seal_id) and not save.offered_seals.has(seal_id):
            offers.append(seal_id)
        if offers.size() == 3:
            break
    save.offered_seals.append_array(offers)
    return offers
