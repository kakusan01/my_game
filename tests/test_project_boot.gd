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
const WEB_CJK_FONT_PATH := "res://assets/fonts/NotoSansCJKsc-Regular.subset.otf"


func run(t) -> void:
    t.assert_true(ProjectSettings.has_setting("application/config/name"), "project has a name")
    t.assert_equal(ProjectSettings.get_setting("gui/theme/custom_font", ""), WEB_CJK_FONT_PATH, "project bundles its Web-safe CJK UI font")
    t.assert_true(ResourceLoader.exists(WEB_CJK_FONT_PATH), "bundled CJK UI font exists")
    if ResourceLoader.exists(WEB_CJK_FONT_PATH):
        var font := load(WEB_CJK_FONT_PATH) as Font
        var required_glyphs := "月祠存档"
        var has_required_glyphs := font != null
        for index in required_glyphs.length():
            has_required_glyphs = has_required_glyphs and font.has_char(required_glyphs.unicode_at(index))
        t.assert_true(has_required_glyphs, "bundled UI font contains required Chinese glyphs")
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
