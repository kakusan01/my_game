extends RefCounted

const GameSaveScript = preload("res://domain/game_save.gd")
const ItemDataScript = preload("res://domain/item_data.gd")
const RecipeDataScript = preload("res://domain/recipe_data.gd")
const SetDefinitionDataScript = preload("res://domain/set_definition_data.gd")
const EquipmentServiceScript = preload("res://domain/equipment_service.gd")
const ExperienceServiceScript = preload("res://systems/experience_service.gd")
const LevelDirectorScript = preload("res://systems/level_director.gd")


func run(t) -> void:
    _test_progression(t)
    _test_invalid_seal_selection_does_not_advance_queue(t)
    _test_switching_saves_replaces_active_seal_offers(t)
    _test_equipment_sets(t)
    _test_crafting(t)


func _test_progression(t) -> void:
    var service = ExperienceServiceScript.new()
    var save = GameSaveScript.new()

    t.assert_equal(service.grant(save, 100), [], "non-milestone levels do not offer seals")
    t.assert_equal(save.level, 2, "experience gains level the save")

    var level_three_offers = service.grant(save, 100)
    t.assert_equal(save.level, 3, "experience reaches the first seal level")
    t.assert_equal(level_three_offers.size(), 3, "level three offers exactly three seals")

    save.seals.append(level_three_offers[0])
    var level_six_offers = service.grant(save, 300)
    t.assert_equal(save.level, 6, "experience reaches the second seal level")
    t.assert_equal(level_six_offers.size(), 3, "level six offers exactly three unused seals")
    for seal_id in level_six_offers:
        t.assert_true(not level_three_offers.has(seal_id), "unselected level-three seals never reappear")

    var level_nine_offers = service.grant(save, 300)
    t.assert_equal(save.level, 9, "experience reaches the third seal level")
    t.assert_equal(level_nine_offers.size(), 3, "level nine offers exactly three unused seals")
    for seal_id in level_nine_offers:
        t.assert_true(not level_three_offers.has(seal_id) and not level_six_offers.has(seal_id), "level nine seals never repeat an earlier offer")

    service.grant(save, 10000)
    t.assert_equal(save.level, 10, "experience cannot exceed the chapter level cap")
    _test_crossed_milestone_queue(t)


func _test_crossed_milestone_queue(t) -> void:
    var director := LevelDirectorScript.new()
    var save := GameSaveScript.new()
    var surfaced: Array[Array] = []
    director.seal_offers_available.connect(func(offers): surfaced.append(offers))
    director.bind_save(save)
    director.grant_experience(800)
    t.assert_equal(save.level, 9, "large experience grant crosses all seal milestones")
    t.assert_equal(surfaced.size(), 1, "only the first crossed milestone is surfaced initially")
    t.assert_equal(surfaced[0].size(), 3, "first surfaced milestone has three choices")
    t.assert_equal(save.pending_seal_offers.size(), 2, "later milestone offers remain queued")
    t.assert_equal(save.seals.size(), 0, "offers are not persisted as selected before a choice")
    director.on_seal_selected(surfaced[0][0])
    t.assert_equal(surfaced.size(), 2, "second milestone surfaces after selecting the first")
    t.assert_equal(save.pending_seal_offers.size(), 1, "one pending milestone remains after advancing")
    t.assert_true(save.seals.has(surfaced[0][0]), "director persists only the selected active seal")
    for seal_id in surfaced[1]:
        t.assert_true(not surfaced[0].has(seal_id), "queued milestone never repeats a surfaced offer")
    director.on_seal_selected(surfaced[1][0])
    t.assert_equal(surfaced.size(), 3, "third milestone surfaces after selecting the second")
    t.assert_equal(save.pending_seal_offers.size(), 0, "all crossed milestones are eventually presented in order")
    for seal_id in surfaced[2]:
        t.assert_true(not surfaced[0].has(seal_id) and not surfaced[1].has(seal_id), "third milestone has no duplicate offers")


func _test_invalid_seal_selection_does_not_advance_queue(t) -> void:
    var director := LevelDirectorScript.new()
    var save := GameSaveScript.new()
    var surfaced: Array[Array] = []
    director.seal_offers_available.connect(func(offers): surfaced.append(offers))
    director.bind_save(save)
    director.grant_experience(500)
    t.assert_equal(surfaced.size(), 1, "first batch surfaces after crossing level three")
    t.assert_equal(save.pending_seal_offers.size(), 1, "level six batch remains pending")
    director.on_seal_selected(&"forged_seal")
    t.assert_equal(surfaced.size(), 1, "invalid ID does not surface the next batch")
    t.assert_equal(save.pending_seal_offers.size(), 1, "invalid ID does not consume queued offers")
    director.on_seal_selected(surfaced[0][0])
    t.assert_equal(surfaced.size(), 2, "valid active ID advances the queue")
    director.on_seal_selected(surfaced[0][0])
    t.assert_equal(surfaced.size(), 2, "duplicate ID does not advance the queue")


func _test_switching_saves_replaces_active_seal_offers(t) -> void:
    var director := LevelDirectorScript.new()
    var old_save := GameSaveScript.new()
    var surfaced: Array[Array] = []
    director.seal_offers_available.connect(func(offers): surfaced.append(offers.duplicate()))
    director.bind_save(old_save)
    director.grant_experience(200)
    var stale_offer_id: StringName = surfaced[0][0]

    var new_save := GameSaveScript.new()
    var new_batch: Array[StringName] = [
        &"dodge_invulnerability",
        &"potion_heal_speed",
        &"melee_finisher_damage",
    ]
    new_save.pending_seal_offers.append(new_batch.duplicate())
    director.bind_save(new_save)

    t.assert_equal(surfaced.size(), 2, "binding a save surfaces its current pending seal batch")
    t.assert_equal(surfaced.back(), new_batch, "the newly bound save surfaces its own pending choices")
    t.assert_equal(new_save.pending_seal_offers.size(), 0, "surfaced choices leave the new save pending queue")
    director.on_seal_selected(stale_offer_id)
    t.assert_true(not new_save.seals.has(stale_offer_id), "an offer from the previous save cannot be persisted")
    director.on_seal_selected(new_batch[0])
    t.assert_true(new_save.seals.has(new_batch[0]), "the newly surfaced save choice remains selectable")
    t.assert_equal(old_save.seals.size(), 0, "switching saves never mutates the previous save")


func _test_equipment_sets(t) -> void:
    var service = EquipmentServiceScript.new()
    var effects = service.calculate(_make_residual_moon_items(2, ItemDataScript.Rarity.PURPLE))
    t.assert_equal(effects[&"potion_heal_speed"], 0.20, "two-piece sustain activates")

    effects = service.calculate(_make_residual_moon_items(3, ItemDataScript.Rarity.PURPLE))
    t.assert_equal(effects[&"extra_energy_proc_chance"], 0.15, "three-piece energy effect activates")

    effects = service.calculate(_make_residual_moon_items(5, ItemDataScript.Rarity.ORANGE))
    t.assert_equal(effects[&"ranged_hit_damage_reduction_duration"], 3.0, "five-piece ranged guard lasts three seconds")

    effects = service.calculate(_make_residual_moon_items(5, ItemDataScript.Rarity.BLUE))
    t.assert_true(not effects.has(&"potion_heal_speed"), "blue set items do not count toward set thresholds")

    effects = service.calculate(_make_residual_moon_items(5, ItemDataScript.Rarity.WHITE))
    t.assert_true(not effects.has(&"extra_energy_proc_chance"), "white set items do not count toward set thresholds")

    effects = service.calculate(_make_set_items(&"vermilion_hunt", 5, ItemDataScript.Rarity.PURPLE))
    t.assert_equal(effects[&"ranged_hit_finisher_crit_proc_chance"], 0.20, "vermilion ranged hits have a twenty percent finisher-crit proc")
    t.assert_equal(effects[&"next_melee_finisher_guaranteed_crit"], 1.0, "vermilion proc grants the next-finisher critical state")
    t.assert_equal(effects[&"ranged_hit_finisher_crit_proc_cooldown_seconds"], 1.0, "vermilion proc has an independent rate limit")


func _test_crafting(t) -> void:
    var service = EquipmentServiceScript.new()
    var recipe = load("res://data/recipes/residual_moon_blade.tres") as RecipeDataScript
    t.assert_equal(recipe.id, &"residual_moon_blade", "blade recipe has a stable ID")

    var insufficient_materials: Dictionary[StringName, int] = {&"red_yan_core": 1}
    t.assert_true(not service.can_craft(recipe, insufficient_materials), "crafting rejects insufficient boss materials")
    t.assert_equal(service.craft(recipe, insufficient_materials), null, "failed crafting has no output")
    t.assert_equal(insufficient_materials[&"red_yan_core"], 1, "failed crafting does not deduct materials")

    var materials: Dictionary[StringName, int] = {&"red_yan_core": 2}
    t.assert_true(service.can_craft(recipe, materials), "boss material unlocks blade recipe")
    var crafted_item = service.craft(recipe, materials)
    t.assert_equal(crafted_item.id, &"residual_blade", "crafting returns the recipe melee weapon")
    t.assert_equal(materials[&"red_yan_core"], 0, "successful crafting deducts required materials")
    t.assert_true(not service.is_direct_drop_allowed(crafted_item), "melee weapons are never direct drops")

    var melee_item = ItemDataScript.new()
    melee_item.slot = ItemDataScript.Slot.MELEE_WEAPON
    melee_item.acquisition = ItemDataScript.Acquisition.BOSS_DROP
    t.assert_equal(melee_item.acquisition, ItemDataScript.Acquisition.CRAFT_ONLY, "melee weapons cannot be classified as Boss drops")


func _make_residual_moon_items(count: int, rarity: ItemDataScript.Rarity) -> Array[ItemDataScript]:
    return _make_set_items(&"residual_moon", count, rarity)


func _make_set_items(set_id: StringName, count: int, rarity: ItemDataScript.Rarity) -> Array[ItemDataScript]:
    var items: Array[ItemDataScript] = []
    for index in count:
        var item = ItemDataScript.new()
        item.id = StringName("%s_%d" % [set_id, index])
        item.rarity = rarity
        item.set_id = set_id
        items.append(item)
    return items
