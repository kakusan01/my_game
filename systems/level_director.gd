class_name LevelDirector
extends Node

const ExperienceServiceScript = preload("res://systems/experience_service.gd")
const RandomSourceScript = preload("res://domain/random_source.gd")

signal seal_cleansed(seal_id: StringName)
signal respawn_requested(position: Vector2)
signal chapter_completed()
signal encounter_reset()
signal loot_revealed(item_id: StringName)
signal seal_offers_available(offers: Array[StringName])

@export var default_respawn_position := Vector2(96, 424)
@export var common_experience := 25
@export var boss_experience := 150

var save: GameSave
var _experience_service = ExperienceServiceScript.new()
var _loot_service: LootService
var _rng: RandomSource = RandomSourceScript.new()
var _cleansed_seals: Dictionary[StringName, bool] = {}
var _seal_nodes: Dictionary[StringName, Node] = {}
var _seal_original_visibility: Dictionary[StringName, bool] = {}
var _seal_original_process_modes: Dictionary[StringName, int] = {}
var _seal_original_collision_layers: Dictionary[StringName, int] = {}
var _seal_original_collision_masks: Dictionary[StringName, int] = {}
var _registered_enemy_ids: Dictionary[StringName, bool] = {}
var _defeated_enemy_ids: Dictionary[StringName, bool] = {}
var _enemies: Dictionary[StringName, Enemy] = {}
var _enemy_start_positions: Dictionary[StringName, Vector2] = {}
var _checkpoint_id: StringName = &"shrine_entrance"
var _checkpoint_position := Vector2.ZERO
var _chapter_complete := false
var _active_seal_offers: Array[StringName] = []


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
	for node in get_tree().get_nodes_in_group(&"level_seal"):
		register_seal(StringName(node.get_meta(&"seal_id", &"")), node)


func bind_save(next_save: GameSave) -> void:
	if save != next_save:
		_active_seal_offers.clear()
		_cleansed_seals.clear()
	save = next_save
	for seal_id in save.seals:
		_cleansed_seals[seal_id] = true
	_sync_registered_seals()
	_present_next_seal_offers()


func configure_loot(next_loot_service: LootService, next_rng: RandomSource) -> void:
	_loot_service = next_loot_service
	_rng = next_rng


func cleanse_seal(seal_id: StringName) -> void:
	if seal_id == &"" or _cleansed_seals.has(seal_id):
		return
	_cleansed_seals[seal_id] = true
	if save != null and not save.seals.has(seal_id):
		save.seals.append(seal_id)
	_sync_seal_node(seal_id)
	seal_cleansed.emit(seal_id)


func is_seal_cleansed(seal_id: StringName) -> bool:
	return _cleansed_seals.has(seal_id)


func register_seal(seal_id: StringName, seal_node: Node) -> void:
	if seal_id == &"" or seal_node == null:
		return
	if not _seal_nodes.has(seal_id) or _seal_nodes[seal_id] != seal_node:
		_seal_original_process_modes[seal_id] = seal_node.process_mode
		if seal_node is CanvasItem:
			_seal_original_visibility[seal_id] = seal_node.visible
		if seal_node is CollisionObject2D:
			_seal_original_collision_layers[seal_id] = seal_node.collision_layer
			_seal_original_collision_masks[seal_id] = seal_node.collision_mask
	_seal_nodes[seal_id] = seal_node
	_sync_seal_node(seal_id)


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
		grant_experience(boss_experience if is_boss else common_experience)
		if not is_boss and _loot_service != null:
			_grant_items(_loot_service.roll_common(_rng))
	if is_boss and enemy_id == &"red_yan":
		_complete_chapter()


func grant_experience(amount: int) -> void:
	if save == null:
		return
	_experience_service.grant(save, amount)
	var game_state := _game_state()
	if game_state != null:
		game_state.set_save(save)
	_present_next_seal_offers()


func on_seal_selected(_seal_id: StringName) -> void:
	if save == null or not _active_seal_offers.has(_seal_id) or save.seals.has(_seal_id):
		return
	save.seals.append(_seal_id)
	_active_seal_offers.clear()
	var game_state := _game_state()
	if game_state != null:
		game_state.set_save(save)
	_present_next_seal_offers()


func _present_next_seal_offers() -> void:
	if not _active_seal_offers.is_empty():
		return
	var offers := _experience_service.surface_next_offers(save)
	if not offers.is_empty():
		_active_seal_offers = offers.duplicate()
		seal_offers_available.emit(offers)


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
		_grant_items(rewards[&"items"])
		var game_state := _game_state()
		if game_state != null:
			game_state.set_save(save)
	chapter_completed.emit()
	var epilogue := get_node_or_null("../CanvasLayer/EpiloguePanel") as Control
	if epilogue != null:
		epilogue.visible = true


func _grant_items(items: Array[ItemData]) -> void:
	if save == null:
		return
	for item in items:
		if item != null and not save.owned_item_ids.has(item.id):
			save.owned_item_ids.append(item.id)
			loot_revealed.emit(item.id)


func _sync_registered_seals() -> void:
	for seal_id in _seal_nodes:
		_sync_seal_node(seal_id)


func _sync_seal_node(seal_id: StringName) -> void:
	if not _seal_nodes.has(seal_id):
		return
	var seal_node := _seal_nodes[seal_id]
	if not is_instance_valid(seal_node):
		return
	var is_cleansed := _cleansed_seals.has(seal_id)
	if seal_node is CanvasItem:
		seal_node.visible = false if is_cleansed else _seal_original_visibility.get(seal_id, true)
	seal_node.process_mode = Node.PROCESS_MODE_DISABLED if is_cleansed else _seal_original_process_modes.get(seal_id, Node.PROCESS_MODE_INHERIT)
	if seal_node is CollisionObject2D:
		seal_node.collision_layer = 0 if is_cleansed else _seal_original_collision_layers.get(seal_id, 1)
		seal_node.collision_mask = 0 if is_cleansed else _seal_original_collision_masks.get(seal_id, 1)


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


func _game_state() -> Node:
	if not is_inside_tree():
		return null
	return get_node_or_null("/root/GameState")
