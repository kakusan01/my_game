class_name RandomSource
extends RefCounted

var _generator := RandomNumberGenerator.new()


func next_float() -> float:
    return _generator.randf()
