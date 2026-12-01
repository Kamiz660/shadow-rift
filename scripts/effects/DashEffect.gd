extends Node2D

## Shadow Dash ribbon effect combining tapered Line2D slipstream,
## fading velocity-ghost chevrons, and GPUParticles2D wake streaks.

var _elapsed: float = 0.0
var _duration: float = 0.36
var _dir: Vector2 = Vector2.RIGHT
var _ribbon: Line2D = null


func configure(params: Dictionary) -> void:
	_dir = (params.get("dir", Vector2.RIGHT) as Vector2).normalized()

	_ribbon = ProceduralTextures.create_tapered_trail(
		14.0,
		Color(0.22, 0.85, 0.98, 0.82),
		Color(0.45, 0.36, 0.96, 0.0),
		true
	)
	_ribbon.points = PackedVector2Array([_dir * 165.0, _dir * 95.0, Vector2.ZERO])
	add_child(_ribbon)

	var wake := ProceduralTextures.create_burst_particles({
		"amount": 20,
		"lifetime": 0.32,
		"direction": -_dir,
		"spread": 32.0,
		"min_speed": 65.0,
		"max_speed": 175.0,
		"color_start": Color(0.22, 0.92, 1.0, 0.9),
		"color_end": Color(0.51, 0.44, 0.97, 0.0),
		"min_scale": 0.32,
		"max_scale": 0.68,
	})
	wake.position = _dir * 75.0
	add_child(wake)
	wake.emitting = true


func _process(delta: float) -> void:
	_elapsed += delta
	if _ribbon != null:
		_ribbon.modulate.a = clampf(1.0 - (_elapsed / _duration), 0.0, 1.0)
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha := (1.0 - p) * 0.78
	var ang := _dir.angle()
	for i in range(3):
		var offset := _dir * (float(i) * 44.0)
		var local_alpha := alpha * (1.0 - float(i) * 0.24)
		var ghost := PackedVector2Array([
			offset + Vector2(16.0, 0.0).rotated(ang),
			offset + Vector2(-9.0, -11.0).rotated(ang),
			offset + Vector2(-4.0, 0.0).rotated(ang),
			offset + Vector2(-9.0, 11.0).rotated(ang),
		])
		draw_colored_polygon(ghost, Color(0.28, 0.68, 0.98, local_alpha))
