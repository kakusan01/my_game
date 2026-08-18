class_name SavePanel
extends PanelContainer

const SaveServiceScript = preload("res://domain/save_service.gd")

var _service := SaveServiceScript.new()


func _ready() -> void:
	_set_status("存档保存在浏览器/本机。可导出备份，或粘贴 JSON 导入。")


func save_current_game() -> void:
	var state: Node = _game_state()
	if state == null or state.save == null:
		_set_status("当前没有可保存的进度。")
		return
	var error: Error = _service.save_game(state.save)
	_set_status("进度已保存。" if error == OK else "保存失败：%s" % error)


func load_saved_game() -> void:
	_apply_save(_service.load_game())
	_set_status("已载入保存的进度。")


func export_current_game() -> void:
	var state: Node = _game_state()
	if state == null or state.save == null:
		_set_status("当前没有可导出的进度。")
		return
	var json: String = _service.export_json(state.save)
	var text_edit := get_node_or_null("Margin/VBox/Json") as TextEdit
	if text_edit != null:
		text_edit.text = json
	DisplayServer.clipboard_set(json)
	_set_status("备份 JSON 已复制到剪贴板。")


func import_pasted_game() -> void:
	var text_edit := get_node_or_null("Margin/VBox/Json") as TextEdit
	if text_edit == null or text_edit.text.strip_edges().is_empty():
		_set_status("请先粘贴导出的 JSON。")
		return
	var parsed: Variant = JSON.parse_string(text_edit.text)
	if not (parsed is Dictionary):
		_set_status("导入失败：JSON 格式无效。")
		return
	_apply_save(_service.import_json(text_edit.text))
	_set_status("备份已导入并应用。")


func _apply_save(save: GameSave) -> void:
	var state: Node = _game_state()
	if state != null:
		state.set_save(save)
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	var director: Node = scene.get_node_or_null("Director") if scene != null else null
	if director != null and director.has_method("bind_save"):
		director.bind_save(save)


func _game_state() -> Node:
	return get_node_or_null("/root/GameState") if is_inside_tree() else null


func _set_status(message: String) -> void:
	var status := get_node_or_null("Margin/VBox/Status") as Label
	if status != null:
		status.text = message
