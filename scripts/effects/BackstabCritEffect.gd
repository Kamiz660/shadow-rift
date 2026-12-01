extends Node2D

## Visceral crimson blood & crit shard burst for Backstab hits (no text popups).

var _elapsed: float = 0.0
var _duration: float = 0.42
var _dir: Vector2 = Vector2.RIGHT
@onready var _particles: CPUParticles2D = $CritParticles


func configure(params: Dictionary) -> void:
	_dir = (params.get("dir", Vector2.RIGHT) as Vector2).normalized()
	if _particles != null:
		_particles.direction = _dir
		_particles.emitting = true


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha := 1.0 - p
	var ang := _dir.angle()
	# Sharp crimson crit cross-slash + blood ring
	var slash_len := lerpf(16.0, 52.0, p)
	draw_line(Vector2(-slash_len, 0).rotated(ang), Vector2(slash_len, 0).rotated(ang), Color(0.96, 0.14, 0.32, alpha), 3.6 * alpha)
	draw_line(Vector2(0, -slash_len * 0.55).rotated(ang), Vector2(0, slash_len * 0.55).rotated(ang), Color(1.0, 0.85, 0.88, alpha), 2.2 * alpha)
	draw_arc(Vector2.ZERO, lerpf(10.0, 42.0, p), 0.0, TAU, 24, Color(0.88, 0.11, 0.28, alpha * 0.8), 2.5 * alpha)
