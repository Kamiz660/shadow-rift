@tool
class_name CollisionSystem
extends RefCounted

## Shared spatial query and segment/radius collision helpers so abilities
## never duplicate enemy hit-detection math.


static func find_enemies_in_radius(enemies: Array, center: Vector2, radius: float) -> Array:
	var hits: Array = []
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var enemy_radius := _get_hurt_radius(enemy)
		if (enemy as Node2D).global_position.distance_to(center) <= radius + enemy_radius:
			hits.append(enemy)
	return hits


static func find_enemies_on_segment(enemies: Array, from_pos: Vector2, to_pos: Vector2, hit_radius: float) -> Array:
	var hits: Array = []
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var pos := (enemy as Node2D).global_position
		if segment_hits_circle(from_pos, to_pos, pos, hit_radius + _get_hurt_radius(enemy)):
			hits.append(enemy)
	return hits


static func segment_hits_circle(from_pos: Vector2, to_pos: Vector2, target_pos: Vector2, total_radius: float) -> bool:
	var closest := Geometry2D.get_closest_point_to_segment(target_pos, from_pos, to_pos)
	return target_pos.distance_to(closest) <= total_radius


static func closest_enemy(enemies: Array, center: Vector2, max_range: float = INF) -> Node2D:
	var best: Node2D = null
	var best_dist_sq := max_range * max_range if max_range < INF else INF
	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var d_sq := (enemy as Node2D).global_position.distance_squared_to(center)
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best = enemy as Node2D
	return best


static func _get_hurt_radius(enemy: Node) -> float:
	if enemy.has_method("get_hurt_radius"):
		return float(enemy.get_hurt_radius())
	return 18.0


static func is_target_in_cone(
	origin: Vector2,
	facing: Vector2,
	radius: float,
	angle_deg: float,
	target_pos: Vector2,
	target_radius: float = 0.0
) -> bool:
	var to_target := target_pos - origin
	var dist := to_target.length()
	if dist > radius + target_radius:
		return false
	if dist <= maxf(6.0, target_radius):
		return true
	var dir := facing.normalized() if facing.length_squared() > 0.0001 else Vector2.RIGHT
	var dot := clampf(dir.dot(to_target / dist), -1.0, 1.0)
	return rad_to_deg(acos(dot)) <= angle_deg * 0.5
