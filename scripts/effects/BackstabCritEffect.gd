extends Node2D

## High-impact crimson crit slash + directional GPUParticles2D shard burst for Backstabs.

var _elapsed: float = 0.0
var _duration: float = 0.45
var _dir: Vector2 = Vector2.RIGHT
var _slash_len: float = 16.0
var _ring_r: float = 10.0


func configure(params: Dictionary) -> void:
	_dir = (params.get("dir", Vector2.RIGHT) as Vector2).normalized()

	var burst := ProceduralTextures.create_burst_particles({
		"amount": 28,
		"lifetime": 0.40,
		"direction": _dir,
		"spread": 52.0,
		"min_speed": 135.0,
		"max_speed": 310.0,
		"gravity": Vector2(0.0, 95.0),
		"color_start": Color(1.0, 0.22, 0.38, 1.0),
		"color_end": Color(0.65, 0.05, 0.22, 0.0),
		"min_scale": 0.38,
		"max_scale": 0.92,
	})
	add_child(burst)
	burst.emitting = true

	var tw := create_tween()
	tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_slash_len", 56.0, 0.24)
	tw.parallel().tween_property(self, "_ring_r", 48.0, 0.34)


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha := 1.0 - p * p
	var ang := _dir.angle()
	# Piercing crimson cross-slash + shock ring
	draw_line(Vector2(-_slash_len, 0.0).rotated(ang), Vector2(_slash_len, 0.0).rotated(ang), Color(0.98, 0.14, 0.32, alpha), 4.2 * alpha)
	draw_line(Vector2(0.0, -_slash_len * 0.6).rotated(ang), Vector2(0.0, _slash_len * 0.6).rotated(ang), Color(1.0, 0.88, 0.92, alpha), 2.4 * alpha)
	draw_arc(Vector2.ZERO, _ring_r, 0.0, TAU, 28, Color(0.92, 0.14, 0.32, alpha * 0.82), 2.6 * alpha)
