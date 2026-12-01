@tool
class_name MovementSystem
extends RefCounted

## Shared movement, dash velocity, knockback decay, and arena boundary clamping.


static func compute_walk_velocity(input_dir: Vector2, speed: float) -> Vector2:
	if input_dir.length_squared() < 0.0001:
		return Vector2.ZERO
	return input_dir.normalized() * speed


static func decay_knockback(knockback: Vector2, delta: float, decay_rate: float = 12.0) -> Vector2:
	if knockback.length_squared() < 1.0:
		return Vector2.ZERO
	return knockback.lerp(Vector2.ZERO, clampf(delta * decay_rate, 0.0, 1.0))


static func clamp_body_to_arena(body: Node2D, margin: float = 18.0) -> void:
	body.global_position = VectorUtils.clamp_to_rect(body.global_position, GameConfig.ARENA_RECT, margin)
