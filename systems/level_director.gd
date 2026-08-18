class_name LevelDirector
extends Node

const ExperienceServiceScript = preload("res://systems/experience_service.gd")
const RandomSourceScript = preload("res://domain/random_source.gd")

signal seal_cleansed(seal_id: StringName)
signal respawn_requested(position: Vector2)
signal chapter_completed()
signal encounter_reset()
signal loot_revealed(item_id: StringName)

@export var default_respawn_position := Vector2(96, 424)
@export var common_experience := 25
@export var boss_experience := 150

var save: GameSave
var _experience_service = ExperienceServiceScript.new()
var _loot_service: LootService
var _rng: RandomSource = RandomSourceScript.new()
var _cleansed_seals: Dictionary[StringName, bool] = {}
var _registered_enemy_ids: Dictionary[StringName, bool] = {}
var _defeated_enemy_ids: Dictionary[StringName, bool] = {}
var _enemies: Dictionary[StringName, Enemy] = {}
var _enemy_start_positions: Dictionary[StringName, Vector2] = {}
var _checkpoint_id: StringName = &"shrine_entrance"
var _checkpoint_position := Vector2.ZERO
var _chapter_complete := false


func _ready() -> void:
	if _checkpoint_position == Vector2.ZERO:
		_checkpoint_position = default_respawn_position
	var game_state := get_node_or_null("/root/GameState")
	if save == null and game_state != null:
		if game_state.save == null:
			game_state.set_save(GameSave.new())
		bind_save(game_state.save)
	if _loot_service == null:
		configure_loot(LootService.new(_load_item_catalog()), RandomSourceScript.new())
	for node in get_tree().get_nodes_in_group(&"level_enemy"):
		if node is Enemy:
			register_enemy(node.enemy_id, node)
			var player := get_node_or_null("../Player") as Node2D
			if player != null:
				node.set_target(player)


func bind_save(next_save: GameSave) -> void:
	save = next_save


func configure_loot(next_loot_service: LootService, next_rng: RandomSource) -> void:
	_loot_service = next_loot_service
	_rng = next_rng


func cleanse_seal(seal_id: StringName) -> void:
	if seal_id == &"" or _cleansed_seals.has(seal_id):
		return
	_cleansed_seals[seal_id] = true
	seal_cleansed.emit(seal_id)


func is_seal_cleansed(seal_id: StringName) -> bool:
	return _cleansed_seals.has(seal_id)


func set_checkpoint(checkpoint_id: StringName, position := Vector2.ZERO) -> void:
	if checkpoint_id == &"":
		return
	_checkpoint_id = checkpoint_id
	_checkpoint_position = position if position != Vector2.ZERO else _checkpoint_position


func respawn_checkpoint_id() -> StringName:
	return _checkpoint_id


func respawn_position() -> Vector2:
	return _checkpoint_position


func register_enemy(enemy_id: StringName, enemy: Enemy = null) -> void:
	if enemy_id == &"":
		return
	_registered_enemy_ids[enemy_id] = true
	if enemy != null:
		_enemies[enemy_id] = enemy
		_enemy_start_positions[enemy_id] = enemy.global_position
		if not enemy.died.is_connected(on_enemy_died):
			enemy.died.connect(on_enemy_died)


func mark_enemy_defeated(enemy_id: StringName) -> void:
	if enemy_id != &"":
		_defeated_enemy_ids[enemy_id] = true


func is_enemy_defeated(enemy_id: StringName) -> bool:
	return _defeated_enemy_ids.has(enemy_id)


func on_enemy_died(enemy_id: StringName, is_boss: bool) -> void:
	mark_enemy_defeated(enemy_id)
	if save != null:
		_experience_service.grant(save, boss_experience if is_boss else common_experience)
	if is_boss and enemy_id == &"red_yan":
		_complete_chapter()


func handle_player_death() -> void:
	_defeated_enemy_ids.clear()
	for enemy_id in _enemies:
		var enemy := _enemies[enemy_id]
		if is_instance_valid(enemy) and not enemy.is_boss:
			enemy.global_position = _enemy_start_positions[enemy_id]
			enemy.health = enemy.max_health
			enemy.is_defeated = false
			enemy.ai_state = Enemy.AiState.IDLE
	encounter_reset.emit()
	respawn_requested.emit(respawn_position())


func chapter_is_completed() -> bool:
	return _chapter_complete


func _complete_chapter() -> void:
	if _chapter_complete:
		return
	_chapter_complete = true
	if save != null and _loot_service != null:
		var rewards := _loot_service.roll_boss(&"red_yan", 1, _rng)
		for material_id in rewards[&"materials"]:
			save.materials[material_id] = save.materials.get(material_id, 0) + rewards[&"materials"][material_id]
		for item in rewards[&"items"]:
			if item != null and not save.owned_item_ids.has(item.id):
				save.owned_item_ids.append(item.id)
				loot_revealed.emit(item.id)
	chapter_completed.emit()
	var epilogue := get_node_or_null("../CanvasLayer/EpiloguePanel") as Control
	if epilogue != null:
		epilogue.visible = true


func _load_item_catalog() -> Array[ItemData]:
	var catalog: Array[ItemData] = []
	for path in [
		"res://data/items/residual_moon_robes.tres",
		"res://data/items/residual_moon_bell.tres",
		"res://data/items/residual_moon_boots.tres",
		"res://data/items/red_yan_lamp_box.tres",
	]:
		var item := load(path) as ItemData
		if item != null:
			catalog.append(item)
	return catalog
