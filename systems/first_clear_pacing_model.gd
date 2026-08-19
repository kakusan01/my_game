class_name FirstClearPacingModel
extends RefCounted

const EXPECTED_SUSTAINED_DPS := 6.0
const EXPECTED_PROGRESS_SPEED := 70.0
const WAVE_TACTICS_SECONDS := 30.0
const GATE_TRANSITION_SECONDS := 20.0
const INTERACTION_SECONDS := 25.0
const ENEMY_ROLE_LEARNING_SECONDS := 25.0
const BOSS_PHASE_LEARNING_SECONDS := 45.0
const SEAL_MILESTONE_DECISION_SECONDS := 30.0
const SEAL_MILESTONE_COUNT := 3
const RECOVERY_ALLOWANCE_SECONDS := 90.0


static func estimate(level_root: Node) -> Dictionary:
	var facts := {
		&"enemy_health": 0.0,
		&"wave_ids": {},
		&"enemy_roles": {},
		&"interaction_count": 0,
		&"progression_gate_count": 0,
		&"boss_phase_count": 0,
		&"player_x": 0.0,
		&"boss_x": 0.0,
	}
	_collect_facts(level_root, facts)
	var enemy_health: float = facts[&"enemy_health"]
	var wave_count: int = facts[&"wave_ids"].size()
	var enemy_role_count: int = facts[&"enemy_roles"].size()
	var interaction_count: int = facts[&"interaction_count"]
	var progression_gate_count: int = facts[&"progression_gate_count"]
	var boss_phase_count: int = facts[&"boss_phase_count"]
	var route_span: float = absf(facts[&"boss_x"] - facts[&"player_x"])

	var combat_seconds := enemy_health / EXPECTED_SUSTAINED_DPS
	var route_seconds := route_span / EXPECTED_PROGRESS_SPEED
	var wave_tactics_seconds := wave_count * WAVE_TACTICS_SECONDS
	var gate_seconds := progression_gate_count * GATE_TRANSITION_SECONDS
	var interaction_seconds := interaction_count * INTERACTION_SECONDS
	var mechanic_learning_seconds := (
		enemy_role_count * ENEMY_ROLE_LEARNING_SECONDS
		+ boss_phase_count * BOSS_PHASE_LEARNING_SECONDS
	)
	var progression_seconds := SEAL_MILESTONE_COUNT * SEAL_MILESTONE_DECISION_SECONDS
	var total_seconds := (
		combat_seconds
		+ route_seconds
		+ wave_tactics_seconds
		+ gate_seconds
		+ interaction_seconds
		+ mechanic_learning_seconds
		+ progression_seconds
		+ RECOVERY_ALLOWANCE_SECONDS
	)
	return {
		&"enemy_health": enemy_health,
		&"wave_count": wave_count,
		&"enemy_role_count": enemy_role_count,
		&"interaction_count": interaction_count,
		&"progression_gate_count": progression_gate_count,
		&"boss_phase_count": boss_phase_count,
		&"route_span": route_span,
		&"combat_seconds": combat_seconds,
		&"route_seconds": route_seconds,
		&"wave_tactics_seconds": wave_tactics_seconds,
		&"gate_seconds": gate_seconds,
		&"interaction_seconds": interaction_seconds,
		&"mechanic_learning_seconds": mechanic_learning_seconds,
		&"progression_seconds": progression_seconds,
		&"recovery_seconds": RECOVERY_ALLOWANCE_SECONDS,
		&"total_seconds": total_seconds,
	}


static func _collect_facts(node: Node, facts: Dictionary) -> void:
	if node is Player:
		facts[&"player_x"] = node.position.x
	if node is Enemy:
		facts[&"enemy_health"] += node.max_health
		var encounter_id: StringName = node.get_meta(&"encounter_id", &"")
		if encounter_id != &"":
			facts[&"wave_ids"][encounter_id] = true
		if node is BossRedYan:
			facts[&"enemy_roles"][&"boss"] = true
			facts[&"boss_phase_count"] += 3
			facts[&"boss_x"] = node.position.x
		else:
			facts[&"enemy_roles"][StringName("archetype_%d" % node.archetype)] = true
	if node is LevelInteraction:
		facts[&"interaction_count"] += 1
	if node.is_in_group(&"encounter_gate") or node.is_in_group(&"boss_progression_gate"):
		facts[&"progression_gate_count"] += 1
	for child in node.get_children():
		_collect_facts(child, facts)
