class_name ItemData
extends Resource

enum Slot { MELEE_WEAPON, RANGED_ARTIFACT, ARMOR, BELL, BOOTS }
enum Rarity { WHITE, GREEN, BLUE, PURPLE, ORANGE }
enum Acquisition { COMMON_DROP, BOSS_DROP, CRAFT_ONLY }

@export var id: StringName
@export var slot: Slot
@export var rarity: Rarity
@export var set_id: StringName
@export var stats: Dictionary[StringName, float] = {}
@export var acquisition: Acquisition = Acquisition.BOSS_DROP
