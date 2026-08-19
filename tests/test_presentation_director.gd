extends RefCounted

const PresentationDirectorScript = preload("res://systems/presentation_director.gd")


func run(t) -> void:
	var presentation := PresentationDirectorScript.new()
	for child_name in [&"Exploration", &"Boss", &"PhaseThree", &"Seal"]:
		var player := AudioStreamPlayer.new()
		player.name = child_name
		presentation.add_child(player)
	presentation._exploration = presentation.get_node("Exploration")
	presentation._boss = presentation.get_node("Boss")
	presentation._phase_three = presentation.get_node("PhaseThree")
	presentation._seal = presentation.get_node("Seal")
	presentation._on_boss_phase_changed(3)
	t.assert_true(presentation.boss_mix_active, "direct phase-three transition establishes the Boss combat mix")
	t.assert_true(presentation.phase_three_layer_active, "direct phase-three transition adds the phase-three layer")
	presentation.free()
