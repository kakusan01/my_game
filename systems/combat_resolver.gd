class_name CombatResolver
extends RefCounted

## A small, data-oriented damage contract usable by player effects and enemies.
class DamageResult:
	var damage := 0.0
	var control_seconds := 0.0
	var interrupted := false
	var defeated := false


static func resolve(hit: Variant, defender: Variant, now_seconds: float) -> DamageResult:
	var result := DamageResult.new()
	var raw_damage := maxf(0.0, _number(hit, &"damage", 0.0))
	var defense := maxf(0.0, _number(defender, &"defense", 0.0))
	result.damage = maxf(0.0, raw_damage - defense)
	result.control_seconds = maxf(0.0, _number(hit, &"control_seconds", 0.0))
	result.interrupted = _bool(hit, &"can_interrupt", false) and now_seconds <= _number(defender, &"interruptible_until", -1.0)
	var health := _number(defender, &"health", -1.0)
	if health >= 0.0:
		result.defeated = health - result.damage <= 0.0
	return result


static func _number(data: Variant, property: StringName, fallback: float) -> float:
	if data is Dictionary:
		return float(data.get(property, fallback))
	if data != null and property in data:
		return float(data.get(property))
	return fallback


static func _bool(data: Variant, property: StringName, fallback: bool) -> bool:
	if data is Dictionary:
		return bool(data.get(property, fallback))
	if data != null and property in data:
		return bool(data.get(property))
	return fallback
