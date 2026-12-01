@tool
class_name VectorUtils
extends RefCounted

## Shared 2D vector, direction, and rear-cone geometry helpers.


static func safe_direction(from_pos: Vector2, to_pos: Vector2, fallback: Vector2 = Vector2.RIGHT) -> Vector2:
	var delta := to_pos - from_pos
	var len_sq := delta.length_squared()
	if len_sq < 0.0001:
		return fallback.normalized() if fallback.length_squared() > 0.0001 else Vector2.RIGHT
	return delta / sqrt(len_sq)


static func is_in_rear_cone(
	attacker_pos: Vector2,
	target_pos: Vector2,
	target_facing: Vector2,
	cone_angle_deg: float
) -> bool:
	var facing := target_facing.normalized() if target_facing.length_squared() > 0.0001 else Vector2.RIGHT
	var rear_dir := -facing
	var to_attacker := safe_direction(target_pos, attacker_pos, rear_dir)
	var half_cone_rad := deg_to_rad(clampf(cone_angle_deg, 1.0, 359.0)) * 0.5
	return rear_dir.dot(to_attacker) >= cos(half_cone_rad)


static func clamp_to_rect(pos: Vector2, bounds: Rect2, margin: float = 0.0) -> Vector2:
	var min_x := bounds.position.x + margin
	var max_x := bounds.position.x + bounds.size.x - margin
	var min_y := bounds.position.y + margin
	var max_y := bounds.position.y + bounds.size.y - margin
	return Vector2(clampf(pos.x, min_x, max_x), clampf(pos.y, min_y, max_y))
