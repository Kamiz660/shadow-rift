@tool
class_name MathUtils
extends RefCounted

## Shared math helpers for angle wrapping, clamping, and progression scaling.


static func clamp_float(value: float, min_val: float, max_val: float) -> float:
	return clampf(value, min_val, max_val)


static func move_toward_angle(current: float, target: float, max_delta: float) -> float:
	var diff := wrapf(target - current, -PI, PI)
	if absf(diff) <= max_delta:
		return target
	return current + signf(diff) * max_delta


static func scale_for_area(base_value: float, area_index: int, per_area_rate: float) -> float:
	var steps := maxi(0, area_index - 1)
	return base_value * (1.0 + float(steps) * per_area_rate)
