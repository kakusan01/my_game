class_name GameSave
extends RefCounted

const CURRENT_VERSION := 1
const EQUIPMENT_SLOTS: Array[StringName] = [
    &"melee_weapon",
    &"ranged_artifact",
    &"armor",
    &"bell",
    &"boots",
]

var version := CURRENT_VERSION
var level := 1
var experience := 0
var seals: Array[StringName] = []
var offered_seals: Array[StringName] = []
var pending_seal_offers: Array[Array] = []
var materials: Dictionary[StringName, int] = {}
var owned_item_ids: Array[StringName] = []
var equipped: Dictionary[StringName, StringName] = {
    &"melee_weapon": &"",
    &"ranged_artifact": &"",
    &"armor": &"",
    &"bell": &"",
    &"boots": &"",
}
