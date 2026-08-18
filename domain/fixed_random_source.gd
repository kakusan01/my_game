class_name FixedRandomSource
extends RandomSource

var _values: Array[float] = []
var _index := 0


func _init(values: Array[float]) -> void:
    _values = values


func next_float() -> float:
    if _values.is_empty():
        return 0.0

    var value := _values[_index % _values.size()]
    _index += 1
    return value
