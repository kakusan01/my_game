extends SceneTree

const TEST_SCRIPTS: Array[String] = [
    "res://tests/test_project_boot.gd",
]


func _init() -> void:
    var framework := TestFramework.new()
    var failure_count := framework.run(TEST_SCRIPTS)

    for failure in framework.failures:
        print("FAIL: %s" % failure)

    print("%d failures" % failure_count)
    if failure_count > 0:
        OS.exit(1)

    OS.exit(0)
