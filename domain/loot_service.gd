class_name LootService
extends RefCounted

const ItemDataScript = preload("res://domain/item_data.gd")

const COMMON_DROP_CHANCE := 0.15
const BOSS_EQUIPMENT_CHANCE := 0.50
const BOSS_MATERIALS := {
    &"red_yan": &"red_yan_core",
}
const BOSS_RARITY_TABLES := {
    1: [
        {&"rarity": ItemDataScript.Rarity.GREEN, &"weight": 0.60},
        {&"rarity": ItemDataScript.Rarity.BLUE, &"weight": 0.30},
        {&"rarity": ItemDataScript.Rarity.PURPLE, &"weight": 0.10},
    ],
    2: [
        {&"rarity": ItemDataScript.Rarity.BLUE, &"weight": 0.60},
        {&"rarity": ItemDataScript.Rarity.PURPLE, &"weight": 0.30},
        {&"rarity": ItemDataScript.Rarity.ORANGE, &"weight": 0.10},
    ],
}

var _catalog: Array[ItemData] = []


func _init(catalog: Array[ItemData] = []) -> void:
    _catalog = catalog


func roll_common(rng: RandomSource) -> Array[ItemData]:
    var drops: Array[ItemData] = []
    if rng.next_float() >= COMMON_DROP_CHANCE:
        return drops

    var pool := _common_pool()
    if not pool.is_empty():
        drops.append(pool[_pick_index(pool.size(), rng)])
    return drops


func roll_boss(boss_id: StringName, chapter: int, rng: RandomSource) -> Dictionary:
    var materials: Dictionary[StringName, int] = {}
    if BOSS_MATERIALS.has(boss_id):
        materials[BOSS_MATERIALS[boss_id]] = 1

    var items: Array[ItemData] = []
    if rng.next_float() < BOSS_EQUIPMENT_CHANCE:
        var pool := _boss_pool(chapter, rng)
        if not pool.is_empty():
            items.append(pool[_pick_index(pool.size(), rng)])
    return {&"materials": materials, &"items": items}


func _common_pool() -> Array[ItemData]:
    return _filter_items(func(item: ItemData) -> bool:
        return item.rarity == ItemDataScript.Rarity.WHITE and item.slot != ItemDataScript.Slot.MELEE_WEAPON
    )


func _boss_pool(chapter: int, rng: RandomSource) -> Array[ItemData]:
    var rarity := _roll_boss_rarity(chapter, rng)
    return _filter_items(func(item: ItemData) -> bool:
        return (
            item.rarity == rarity
            and (chapter > 1 or item.set_id == &"residual_moon")
            and item.slot != ItemDataScript.Slot.MELEE_WEAPON
            and item.slot in [ItemDataScript.Slot.ARMOR, ItemDataScript.Slot.BELL, ItemDataScript.Slot.BOOTS, ItemDataScript.Slot.RANGED_ARTIFACT]
        )
    )


func _roll_boss_rarity(chapter: int, rng: RandomSource) -> ItemData.Rarity:
    var table: Array = BOSS_RARITY_TABLES.get(chapter, BOSS_RARITY_TABLES[2])
    var roll := rng.next_float()
    var cumulative_weight := 0.0
    for entry in table:
        cumulative_weight += entry[&"weight"]
        if roll < cumulative_weight:
            return entry[&"rarity"]
    return table.back()[&"rarity"]


func _filter_items(predicate: Callable) -> Array[ItemData]:
    var items: Array[ItemData] = []
    for item in _catalog:
        if item != null and predicate.call(item):
            items.append(item)
    return items


func _pick_index(pool_size: int, rng: RandomSource) -> int:
    return min(int(rng.next_float() * pool_size), pool_size - 1)
