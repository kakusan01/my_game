class_name ItemData
extends Resource

enum Slot { MELEE_WEAPON, RANGED_ARTIFACT, ARMOR, BELL, BOOTS }
enum Rarity { WHITE, GREEN, BLUE, PURPLE, ORANGE }
enum Acquisition { COMMON_DROP, BOSS_DROP, CRAFT_ONLY }

@export var id: StringName
@export var slot: Slot = Slot.MELEE_WEAPON:
    set(value):
        slot = value
        if slot == Slot.MELEE_WEAPON:
            acquisition = Acquisition.CRAFT_ONLY
@export var rarity: Rarity
@export var set_id: StringName
@export var stats: Dictionary[StringName, float] = {}
@export var acquisition: Acquisition = Acquisition.CRAFT_ONLY:
    set(value):
        acquisition = Acquisition.CRAFT_ONLY if slot == Slot.MELEE_WEAPON else value
