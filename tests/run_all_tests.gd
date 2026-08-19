extends SceneTree

const TestFrameworkScript = preload("res://tests/test_framework.gd")
const TestSaveServiceScript = preload("res://tests/test_save_service.gd")

const TEST_SCRIPTS: Array[String] = [
    "res://tests/test_project_boot.gd",
    "res://tests/test_content_data.gd",
    "res://tests/test_player_combat_state.gd",
    "res://tests/test_hud_form_binding.gd",
    "res://tests/test_player_combat_effects.gd",
    "res://tests/test_combat_resolver.gd",
	"res://tests/test_presentation_director.gd",
    "res://tests/test_progression_and_equipment.gd",
	"res://tests/test_inventory_ui_binding.gd",
    "res://tests/test_loot_service.gd",
	"res://tests/test_level_director.gd",
	"res://tests/test_save_service.gd",
	"res://tests/test_final_release_fix.gd",
]


func _init() -> void:
    var framework = TestFrameworkScript.new()
    var failure_count := framework.run(TEST_SCRIPTS)

    for failure in framework.failures:
        print("FAIL: %s" % failure)

    print("%d failures" % failure_count)
    quit(failure_count)
