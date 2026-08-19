class_name EquipmentService
extends RefCounted

const RESIDUAL_MOON_SET = preload("res://data/sets/residual_moon.tres")
const SHADOW_STEP_SET = preload("res://data/sets/shadow_step.tres")
const BLACK_ARMOR_SET = preload("res://data/sets/black_armor.tres")
const THUNDER_BREAK_SET = preload("res://data/sets/thunder_break.tres")
const VERMILION_HUNT_SET = preload("res://data/sets/vermilion_hunt.tres")

const SETS: Array[SetDefinitionData] = [
    RESIDUAL_MOON_SET,
    SHADOW_STEP_SET,
    BLACK_ARMOR_SET,
    THUNDER_BREAK_SET,
    VERMILION_HUNT_SET,
]


func calculate(items: Array[ItemData]) -> Dictionary[StringName, float]:
    var effects: Dictionary[StringName, float] = {}
    var piece_counts: Dictionary[StringName, int] = {}

    for item in items:
        if item == null:
            continue
        for stat_id in item.stats:
            effects[stat_id] = effects.get(stat_id, 0.0) + item.stats[stat_id]
        if item.rarity >= ItemData.Rarity.PURPLE and not item.set_id.is_empty():
            piece_counts[item.set_id] = piece_counts.get(item.set_id, 0) + 1

    for set_definition in SETS:
        _apply_set_effects(effects, set_definition, piece_counts.get(set_definition.set_id, 0))
    return effects


func can_craft(recipe: RecipeData, materials: Dictionary[StringName, int]) -> bool:
    if recipe == null or recipe.output_item == null or recipe.output_item.slot != ItemData.Slot.MELEE_WEAPON:
        return false
    for material_id in recipe.required_materials:
        if materials.get(material_id, 0) < recipe.required_materials[material_id]:
            return false
    return true


func craft(recipe: RecipeData, materials: Dictionary[StringName, int]) -> ItemData:
    if not can_craft(recipe, materials):
        return null
    for material_id in recipe.required_materials:
        materials[material_id] -= recipe.required_materials[material_id]
    return recipe.output_item


func is_direct_drop_allowed(item: ItemData) -> bool:
    return item != null and item.slot != ItemData.Slot.MELEE_WEAPON and item.acquisition != ItemData.Acquisition.CRAFT_ONLY


func _apply_set_effects(effects: Dictionary[StringName, float], set_definition: SetDefinitionData, piece_count: int) -> void:
    for threshold in set_definition.threshold_effects:
        if piece_count < threshold:
            continue
        var threshold_effects: Dictionary = set_definition.threshold_effects[threshold]
        for effect_id in threshold_effects:
            effects[effect_id] = effects.get(effect_id, 0.0) + threshold_effects[effect_id]
