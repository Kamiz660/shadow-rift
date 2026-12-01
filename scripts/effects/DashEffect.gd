extends Node2D

var _elapsed: float = 0.0
var _duration: float = 0.35
var _dir: Vector2 = Vector2.RIGHT


func configure(params: Dictionary) -> void:
	_dir = (params.get("dir", Vector2.RIGHT) as Vector2).normalized()


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha := (1.0 - p) * 0.75
	var ang := _dir.angle()
	for i in range(3):
		var offset := _dir * (float(i) * 42.0)
		var local_alpha := alpha * (1.0 - float(i) * 0.22)
		var ghost := PackedVector2Array([
			offset + Vector2(15.0, 0.0).rotated(ang),
			offset + Vector2(-10.0, -11.0).rotated(ang),
			offset + Vector2(-10.0, 11.0).rotated(ang),
		])
		draw_colored_polygon(ghost, Color(0.42, 0.45, 0.98, local_alpha))
	draw_line(Vector2.ZERO, _dir * 165.0, Color(0.22, 0.85, 0.98, alpha * 0.8), 4.0 * (1.0 - p))
