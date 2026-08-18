class_name BossRedYan
extends Enemy

signal phase_changed(phase: int)

const PHASE_TWO_THRESHOLD := 0.67
const PHASE_THREE_THRESHOLD := 0.34
const TRANSITION_INVULNERABILITY_SECONDS := 0.8

@export var phase := 1

var transition_invulnerable_until := 0.0
var next_dangerous_action_at := 0.0
var alternate_melee_next := true

@onready var _warning_sfx: AudioStreamPlayer2D = get_node_or_null("WarningSfx")


func _ready() -> void:
	is_boss = true
	enemy_id = &"red_yan"
	super._ready()
	action_telegraphed.connect(_on_boss_action_telegraphed)
	_apply_phase_visual()


func take_damage(amount: float, source: Node = null) -> void:
	if is_transition_invulnerable(_now_seconds()):
		return
	super.take_damage(amount, source)
	refresh_phase(_now_seconds())


func refresh_phase(now_seconds: float) -> void:
	var next_phase := _phase_for_health()
	if next_phase == phase:
		return
	phase = next_phase
	transition_invulnerable_until = now_seconds + TRANSITION_INVULNERABILITY_SECONDS
	_apply_phase_visual()
	phase_changed.emit(phase)


func is_transition_invulnerable(now_seconds: float) -> bool:
	return now_seconds < transition_invulnerable_until


func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	refresh_phase(_now_seconds())
	super._physics_process(delta)
	_run_boss_actions(_now_seconds())


func _run_boss_actions(now: float) -> void:
	if target == null or not is_instance_valid(target) or now < next_dangerous_action_at:
		return
	if phase == 1:
		action_telegraphed.emit(&"回风斩_dash", Color("5f8fe8"))
		interruptible_until = now + 0.35
		next_dangerous_action_at = now + 1.0
	elif phase == 2:
		action_telegraphed.emit(&"ghostfire_镇魂钉_缚灵符", Color("8a6ed1"))
		interruptible_until = now + 0.45
		next_dangerous_action_at = now + 0.85
	else:
		action_telegraphed.emit(&"contract_rift", Color("4b174f"))
		var action := &"回风斩_dash" if alternate_melee_next else &"ghostfire_镇魂钉_缚灵符"
		action_telegraphed.emit(action, Color("7a3f91"))
		interruptible_until = now + 0.35
		alternate_melee_next = not alternate_melee_next
		next_dangerous_action_at = now + 0.55


func _phase_for_health() -> int:
	if max_health <= 0.0:
		return 3
	var ratio := health / max_health
	if ratio >= PHASE_TWO_THRESHOLD:
		return 1
	if ratio >= PHASE_THREE_THRESHOLD:
		return 2
	return 3


func _apply_phase_visual() -> void:
	if _visual == null:
		return
	# The three boss phases live in the lower atlas band. Orange enters only in phase three.
	_base_visual_region = Rect2((phase - 1) * 384.0, 600.0, 384.0, 320.0)
	_visual.region_rect = _base_visual_region
	_visual.modulate = Color("fff0d0") if phase >= 3 else Color.WHITE


func _on_boss_action_telegraphed(_action_name: StringName, _color: Color) -> void:
	if _warning_sfx != null and not _warning_sfx.playing:
		_warning_sfx.play()
