class_name Hud
extends CanvasLayer

const AbilityDataScript = preload("res://domain/ability_data.gd")

var current_form := AbilityData.Form.MELEE
var visible_ability_ids := PackedStringArray()
var visible_abilities: Array[AbilityData] = []
var ability_names := PackedStringArray()
var cooldown_labels := PackedStringArray()
var ability_disabled := PackedByteArray()
var energy_bar_visible := false
var energy_segments := PackedByteArray()
var equipment_stats: Dictionary[StringName, float] = {}
var applied_stats_text := ""
var health_text := "生命 100 / 100"
var _player: Player

var _abilities: Array[AbilityData] = [
	preload("res://data/abilities/melee_q.tres"),
	preload("res://data/abilities/melee_e.tres"),
	preload("res://data/abilities/melee_r.tres"),
	preload("res://data/abilities/ranged_q.tres"),
	preload("res://data/abilities/ranged_e.tres"),
	preload("res://data/abilities/ranged_r.tres"),
]
var _combat_state: PlayerCombatState

@onready var _form_label: Label = get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/FormLabel")
@onready var _health_label: Label = get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/Health")
@onready var _energy_bar: HBoxContainer = get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/EnergyBar")
@onready var _equipment_label: Label = get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/EquipmentStats")
@onready var _ability_labels: Array[Label] = [
	get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/Abilities/Q"),
	get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/Abilities/E"),
	get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/Abilities/R"),
]
@onready var _ability_icons: Array[TextureRect] = [
	get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/Abilities/QIcon"),
	get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/Abilities/EIcon"),
	get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/Abilities/RIcon"),
]
@onready var _music_slider: HSlider = get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/AudioControls/Music")
@onready var _sfx_slider: HSlider = get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/AudioControls/Sfx")
@onready var _ui_slider: HSlider = get_node_or_null("MarginContainer/PanelContainer/VBoxContainer/AudioControls/Ui")

var _icon_atlas: Texture2D = preload("res://assets/ui/skill_icons.png")


func _ready() -> void:
	_bind_audio_slider(_music_slider, &"Music")
	_bind_audio_slider(_sfx_slider, &"Sfx")
	_bind_audio_slider(_ui_slider, &"Ui")
	var game_state := get_node_or_null("/root/GameState")
	if game_state != null:
		bind_game_state(game_state)
	call_deferred("_bind_scene_player")


func _bind_scene_player() -> void:
	if get_tree() != null and get_tree().current_scene != null:
		var player := get_tree().current_scene.find_child("Player", true, false) as Player
		if player != null:
			bind_player(player)


func bind_player(player: Player) -> void:
	if _player != null and _player.health_changed.is_connected(_on_health_changed):
		_player.health_changed.disconnect(_on_health_changed)
	_player = player
	if not player.health_changed.is_connected(_on_health_changed):
		player.health_changed.connect(_on_health_changed)
	bind_combat_state(player.combat_state)
	_on_health_changed(player.health, player.max_health)


func _on_health_changed(current: float, maximum: float) -> void:
	health_text = "生命 %d / %d" % [ceili(current), ceili(maximum)]
	if _health_label != null:
		_health_label.text = health_text


func bind_combat_state(state: PlayerCombatState) -> void:
	if _combat_state != null and _combat_state.form_changed.is_connected(_on_form_changed):
		_combat_state.form_changed.disconnect(_on_form_changed)
	_combat_state = state
	current_form = state.form
	state.form_changed.connect(_on_form_changed)
	_refresh()


func bind_game_state(state: Node) -> void:
	if state == null:
		return
	if not state.is_connected("equipment_stats_changed", _on_equipment_stats_changed):
		state.connect("equipment_stats_changed", _on_equipment_stats_changed)
	_on_equipment_stats_changed(state.get("equipment_stats") as Dictionary)


func _on_equipment_stats_changed(stats: Dictionary) -> void:
	equipment_stats = stats.duplicate()
	var lines: Array[String] = []
	var supported := {
		&"attack": "attack", &"melee_attack": "近战", &"ranged_attack": "远程",
		&"defense": "防御", &"damage_reduction": "减伤", &"melee_damage_reduction": "近战减伤",
		&"move_speed": "移速", &"energy_capacity": "符能上限", &"energy_recovery": "回能",
		&"critical_chance": "暴击", &"critical_multiplier": "暴伤", &"control_duration": "控制",
		&"potion_heal_speed": "恢复增幅", &"extra_energy_proc_chance": "残月回能",
		&"ranged_hit_damage_reduction": "远程护符",
	}
	for stat_id in equipment_stats:
		if supported.has(stat_id):
			lines.append("%s +%s" % [supported[stat_id], equipment_stats[stat_id]])
	applied_stats_text = "装备加成：" + ("、".join(lines) if not lines.is_empty() else "无")
	if _equipment_label != null:
		_equipment_label.text = applied_stats_text


func set_abilities(abilities: Array[AbilityData]) -> void:
	_abilities = abilities.duplicate()
	_refresh()


func _process(_delta: float) -> void:
	if _combat_state != null:
		_refresh()


func _on_form_changed(form: AbilityData.Form) -> void:
	current_form = form
	_refresh()


func _refresh() -> void:
	visible_abilities.clear()
	visible_ability_ids = PackedStringArray()
	ability_names = PackedStringArray()
	cooldown_labels = PackedStringArray()
	ability_disabled = PackedByteArray()

	for ability in _abilities:
		if ability.form == current_form:
			visible_abilities.append(ability)
			visible_ability_ids.append(str(ability.id))
			ability_names.append(str(ability.id))
			var remaining := _cooldown_remaining(ability)
			cooldown_labels.append("" if remaining <= 0.0 else "%.1f" % remaining)
			ability_disabled.append(1 if _is_disabled(ability, remaining) else 0)

	energy_bar_visible = current_form == AbilityData.Form.RANGED
	energy_segments = PackedByteArray()
	if energy_bar_visible:
		var energy := _combat_state.energy if _combat_state != null else 0
		var cap := _combat_state.energy_cap if _combat_state != null else 9
		for segment in cap:
			energy_segments.append(1 if segment < energy else 0)
	_update_view()


func _cooldown_remaining(ability: AbilityData) -> float:
	if _combat_state == null:
		return 0.0
	return maxf(0.0, _combat_state.cooldown_ends.get(ability.id, 0.0) - _now_seconds())


func _is_disabled(ability: AbilityData, cooldown_remaining: float) -> bool:
	if cooldown_remaining > 0.0:
		return true
	return ability.form == AbilityData.Form.RANGED and _combat_state != null and _combat_state.energy < ability.energy_cost


func _now_seconds() -> float:
	return Time.get_ticks_msec() / 1000.0


func _update_view() -> void:
	if _form_label != null:
		_form_label.text = "远程形态" if current_form == AbilityData.Form.RANGED else "近战形态"
	if _energy_bar != null:
		_energy_bar.visible = energy_bar_visible
		while _energy_bar.get_child_count() < energy_segments.size():
			var extra := ColorRect.new()
			extra.custom_minimum_size = Vector2(22, 8)
			_energy_bar.add_child(extra)
		for index in _energy_bar.get_child_count():
			var segment := _energy_bar.get_child(index) as ColorRect
			if segment != null:
				segment.visible = index < energy_segments.size()
				segment.color = Color("64d9ff") if index < energy_segments.size() and energy_segments[index] else Color("263247")
	for index in mini(_ability_labels.size(), visible_abilities.size()):
		var label := _ability_labels[index]
		if label != null:
			var cooldown := cooldown_labels[index]
			label.text = "%s  %s%s" % [["Q", "E", "R"][index], ability_names[index], "  " + cooldown if not cooldown.is_empty() else ""]
			label.modulate = Color("7f8795") if ability_disabled[index] else Color.WHITE
		var icon := _ability_icons[index]
		if icon != null:
			icon.texture = _icon_for(index, current_form)
			icon.modulate = Color("707789") if ability_disabled[index] else Color.WHITE


func _icon_for(slot: int, form: AbilityData.Form) -> AtlasTexture:
	var atlas_texture := AtlasTexture.new()
	atlas_texture.atlas = _icon_atlas
	var row_y := 512.0 if form == AbilityData.Form.RANGED else 48.0
	var column_x: float = [32.0, 480.0, 912.0][clampi(slot, 0, 2)]
	atlas_texture.region = Rect2(column_x, row_y, 400.0, 420.0)
	return atlas_texture


func _bind_audio_slider(slider: HSlider, bus_name: StringName) -> void:
	if slider == null:
		return
	slider.value_changed.connect(func(value: float) -> void:
		var index := AudioServer.get_bus_index(bus_name)
		if index >= 0:
			AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.0001)))
	)
