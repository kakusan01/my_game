extends RefCounted


func run(t: TestFramework) -> void:
    t.assert_true(ProjectSettings.has_setting("application/config/name"), "project has a name")
    t.assert_true(InputMap.has_action("switch_form"), "form switch action exists")
