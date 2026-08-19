class_name TestFramework
extends RefCounted

var failures: Array[String] = []


func assert_true(value: bool, message: String) -> void:
    if not value:
        failures.append(message)


func assert_equal(actual: Variant, expected: Variant, message: String) -> void:
    if actual != expected:
        failures.append("%s (expected %s, got %s)" % [message, expected, actual])


func run(test_scripts: Array[String]) -> int:
    for test_path in test_scripts:
        var test_script := load(test_path) as Script
        if test_script == null:
            failures.append("could not load test script: %s" % test_path)
            continue

        if not test_script.can_instantiate():
            failures.append("could not instantiate test script: %s" % test_path)
            continue

        var test_case: Object = test_script.new()
        if not test_case.has_method("run"):
            failures.append("test script has no run method: %s" % test_path)
            continue

        test_case.run(self)

    return failures.size()
