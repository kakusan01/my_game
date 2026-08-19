class_name PresentationDirector
extends Node

const FADE_SECONDS := 1.35

var boss_mix_active := false
var phase_three_layer_active := false

@onready var _exploration: AudioStreamPlayer = $Exploration
@onready var _boss: AudioStreamPlayer = $Boss
@onready var _phase_three: AudioStreamPlayer = $PhaseThree
@onready var _seal: AudioStreamPlayer = $Seal
@onready var _boss_node: BossRedYan = get_node_or_null("../BossRedYan") as BossRedYan
@onready var _hud: Hud = get_node_or_null("../CanvasLayer/Hud") as Hud
@onready var _player: Player = get_node_or_null("../Player") as Player


func _ready() -> void:
	_set_loop(_exploration)
	_set_loop(_boss)
	_set_loop(_phase_three)
	_exploration.play()
	if _boss_node != null:
		_boss_node.phase_changed.connect(_on_boss_phase_changed)
	if _hud != null and _player != null:
		_hud.bind_combat_state(_player.combat_state)
	var director := get_node_or_null("../Director")
	if director != null and director.has_signal("seal_cleansed"):
		director.seal_cleansed.connect(_on_seal_cleansed)


func _on_boss_phase_changed(phase: int) -> void:
	if phase >= 2:
		_ensure_boss_mix()
	if phase >= 3:
		if not _phase_three.playing:
			_phase_three.volume_db = -30.0
			if is_inside_tree():
				_phase_three.play()
		if is_inside_tree():
			create_tween().tween_property(_phase_three, "volume_db", -7.0, 0.8)
		else:
			_phase_three.volume_db = -7.0
		phase_three_layer_active = true


func _ensure_boss_mix() -> void:
	if not _boss.playing:
		_boss.volume_db = -36.0
		if is_inside_tree():
			_boss.play()
	if is_inside_tree():
		var tween := create_tween().set_parallel(true)
		tween.tween_property(_exploration, "volume_db", -36.0, FADE_SECONDS)
		tween.tween_property(_boss, "volume_db", -4.0, FADE_SECONDS)
	else:
		_exploration.volume_db = -36.0
		_boss.volume_db = -4.0
	boss_mix_active = true


func _on_seal_cleansed(_seal_id: StringName) -> void:
	_seal.play()


func _set_loop(player: AudioStreamPlayer) -> void:
	if player != null and player.stream is AudioStreamOggVorbis:
		(player.stream as AudioStreamOggVorbis).loop = true
