class_name EnemyTelegraph
extends Node2D

var color := Color("6c8ee8")
var action_name: StringName = &""
var visible_until := 0.0
var radius := 38.0


func _process(_delta: float) -> void:
	if not is_warning_visible():
		queue_free()
		return
	queue_redraw()


func show_telegraph(next_action_name: StringName, next_color: Color, lifetime_seconds := 0.55) -> void:
	action_name = next_action_name
	color = next_color
	radius = 64.0 if action_name == &"contract_rift" else 38.0
	visible_until = _now_seconds() + maxf(0.05, lifetime_seconds)
	queue_redraw()


func is_warning_visible() -> bool:
	return _now_seconds() < visible_until


func _draw() -> void:
	if not is_warning_visible():
		return
	var fill := Color(color, 0.24)
	draw_circle(Vector2.ZERO, radius, fill)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 28, color, 3.0, true)
	if action_name == &"contract_rift":
		# Purple-black nested ground glyph: distinct from cyan control rings.
		draw_arc(Vector2.ZERO, radius * 0.7, 0.0, TAU, 8, Color("9a5bd1"), 2.0, true)
		draw_arc(Vector2.ZERO, radius * 0.56, 0.0, TAU, 20, Color("120817"), 7.0, true)
		for angle in range(0, 360, 45):
			var direction := Vector2.RIGHT.rotated(deg_to_rad(angle))
			draw_line(direction * radius * 0.28, direction * radius * 0.88, Color("26102f"), 3.0)


func _now_seconds() -> float:
	return Time.get_ticks_msec() / 1000.0
