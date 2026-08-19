class_name LevelInteraction
extends Area2D

enum Kind { SEAL, CHECKPOINT, ALTAR, INVENTORY }

@export var kind := Kind.SEAL
@export var interaction_id: StringName = &""
@export var prompt_text := "F 互动"
@export var health_recovery_per_second := 20.0

var _nearby_player: Player
var _prompt: Label
var _recovering_player: Player


func _ready() -> void:
	set_process(false)
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 54.0
	shape.shape = circle
	add_child(shape)
	_prompt = Label.new()
	_prompt.position = Vector2(-72, -78)
	_prompt.size = Vector2(144, 32)
	_prompt.text = prompt_text
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.visible = false
	add_child(_prompt)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	var director := get_node_or_null("../Director")
	if kind == Kind.SEAL and director != null and director.is_seal_cleansed(interaction_id):
		visible = false
		monitoring = false


func _unhandled_input(event: InputEvent) -> void:
	if _nearby_player != null and event.is_action_pressed("interact"):
		activate(_nearby_player)
		get_viewport().set_input_as_handled()


func activate(player: Player) -> void:
	var director := get_node_or_null("../Director")
	if director == null:
		return
	match kind:
		Kind.SEAL:
			director.cleanse_seal(interaction_id)
			visible = false
			monitoring = false
		Kind.CHECKPOINT:
			director.set_checkpoint(interaction_id, global_position)
			_start_health_recovery(player)
		Kind.ALTAR:
			director.set_checkpoint(interaction_id, global_position)
			_start_health_recovery(player)
			director.show_run_ui(&"altar")
		Kind.INVENTORY:
			director.show_run_ui(&"inventory")


func _process(delta: float) -> void:
	if not is_instance_valid(_recovering_player) or _recovering_player.health >= _recovering_player.max_health:
		_recovering_player = null
		set_process(false)
		return
	_recovering_player.recover_health(health_recovery_per_second * maxf(0.0, delta))
	if _recovering_player.health >= _recovering_player.max_health:
		_recovering_player = null
		set_process(false)


func _start_health_recovery(player: Player) -> void:
	_recovering_player = player
	set_process(is_instance_valid(_recovering_player) and _recovering_player.health < _recovering_player.max_health)


func _on_body_entered(body: Node) -> void:
	if body is Player:
		_nearby_player = body
		_prompt.visible = true


func _on_body_exited(body: Node) -> void:
	if body == _nearby_player:
		_nearby_player = null
		_prompt.visible = false
