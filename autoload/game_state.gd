extends Node

signal save_changed

var save: GameSave


func set_save(next_save: GameSave) -> void:
    save = next_save
    save_changed.emit()
