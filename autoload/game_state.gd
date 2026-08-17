extends Node

const GameSave = preload("res://domain/game_save.gd")

signal save_changed

var save: GameSave


func set_save(next_save: GameSave) -> void:
    save = next_save
    save_changed.emit()
