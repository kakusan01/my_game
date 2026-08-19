extends RefCounted

const ItemDataScript = preload("res://domain/item_data.gd")
const LootServiceScript = preload("res://domain/loot_service.gd")
const FixedRandomSourceScript = preload("res://domain/fixed_random_source.gd")


func run(t) -> void:
    var catalog := _make_catalog()
    var service = LootServiceScript.new(catalog)

    var common_loot := service.roll_common(FixedRandomSourceScript.new([0.14, 0.0]))
    t.assert_equal(common_loot.size(), 1, "0.14 receives the 15 percent common white drop")
    t.assert_equal(common_loot[0].rarity, ItemDataScript.Rarity.WHITE, "common drop is white")

    t.assert_equal(service.roll_common(FixedRandomSourceScript.new([0.15])).size(), 0, "0.15 receives no common drop")

    var boss := service.roll_boss(&"red_yan", 1, FixedRandomSourceScript.new([0.0, 0.99]))
    t.assert_true(boss.materials.has(&"red_yan_core"), "boss always yields its material")
    for item in boss.items:
        t.assert_true(item.rarity >= ItemDataScript.Rarity.GREEN, "boss equipment is green or higher")
        t.assert_true(item.rarity < ItemDataScript.Rarity.ORANGE, "chapter-one boss cannot drop orange equipment")
        t.assert_true(item.slot != ItemDataScript.Slot.MELEE_WEAPON, "boss never directly drops a melee weapon")

    var final_chapter_one_pick := service.roll_boss(&"red_yan", 1, FixedRandomSourceScript.new([0.0, 0.99]))
    t.assert_equal(final_chapter_one_pick.items[0].set_id, &"residual_moon", "chapter-one boss never rolls a future set")


func _make_catalog() -> Array[ItemDataScript]:
    var common_item := ItemDataScript.new()
    common_item.id = &"common_robes"
    common_item.slot = ItemDataScript.Slot.ARMOR
    common_item.rarity = ItemDataScript.Rarity.WHITE
    common_item.acquisition = ItemDataScript.Acquisition.COMMON_DROP

    var future_armor := ItemDataScript.new()
    future_armor.id = &"future_armor"
    future_armor.slot = ItemDataScript.Slot.ARMOR
    future_armor.rarity = ItemDataScript.Rarity.PURPLE
    future_armor.set_id = &"shadow_step"
    future_armor.acquisition = ItemDataScript.Acquisition.BOSS_DROP

    return [
        common_item,
        load("res://data/items/residual_moon_robes.tres"),
        load("res://data/items/residual_moon_bell.tres"),
        load("res://data/items/residual_moon_boots.tres"),
        load("res://data/items/red_yan_lamp_box.tres"),
        load("res://data/items/residual_blade.tres"),
        future_armor,
    ]
