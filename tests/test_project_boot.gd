extends RefCounted

const EXPECTED_KEYCODES = {
    &"move_left": 65, # A
    &"move_right": 68, # D
    &"jump": 75, # K
    &"attack": 74, # J
    &"dodge": 32, # Space
    &"switch_form": 4194325, # Shift
    &"skill_q": 81, # Q
    &"skill_e": 69, # E
    &"skill_r": 82, # R
}


func run(t: TestFramework) -> void:
    t.assert_true(ProjectSettings.has_setting("application/config/name"), "project has a name")
    for action in EXPECTED_KEYCODES:
        t.assert_true(InputMap.has_action(action), "%s action exists" % action)
        var events := InputMap.action_get_events(action)
        t.assert_equal(events.size(), 1, "%s has exactly one key binding" % action)
        if events.is_empty():
            continue

        var event := events[0] as InputEventKey
        t.assert_true(event != null, "%s is bound to a keyboard key" % action)
        if event != null:
            t.assert_equal(event.keycode, EXPECTED_KEYCODES[action], "%s uses the specified keycode" % action)
