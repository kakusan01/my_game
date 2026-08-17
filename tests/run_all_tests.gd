extends SceneTree

const TestFrameworkScript = preload("res://tests/test_framework.gd")

const TEST_SCRIPTS: Array[String] = [
    "res://tests/test_project_boot.gd",
]


func _init() -> void:
    var framework = TestFrameworkScript.new()
    var failure_count := framework.run(TEST_SCRIPTS)

    for failure in framework.failures:
        print("FAIL: %s" % failure)

    print("%d failures" % failure_count)
    quit(failure_count)
