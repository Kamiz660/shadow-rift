extends Node2D

## Shadow Dash ribbon effect combining tapered Line2D slipstream,
## layered silhouette afterimages, and GPUParticles2D wake streaks.
## Escalates intensity when chaining E-Mark Dash resets.

var _elapsed: float = 0.0
var _duration: float = 0.44
var _dir: Vector2 = Vector2.RIGHT
var _is_reset: bool = false
var _chain: int = 0
var _ribbon: Line2D = null
var _secondary_ribbon: Line2D = null


func configure(params: Dictionary) -> void:
	_dir = (params.get("dir", Vector2.RIGHT) as Vector2).normalized()
	_is_reset = bool(params.get("is_reset", false))
	_chain = int(params.get("chain", 0))
	_duration = 0.56 if _is_reset else 0.44

	var primary_col := Color(0.75, 0.45, 1.0, 0.92) if _is_reset else Color(0.22, 0.88, 0.98, 0.85)
	var end_col := Color(0.98, 0.75, 0.14, 0.0) if (_is_reset or _chain >= 2) else Color(0.45, 0.36, 0.96, 0.0)
	var len_reach := 215.0 if _is_reset else 175.0

	_ribbon = ProceduralTextures.create_tapered_trail(
		18.0 if _is_reset else 14.0,
		primary_col,
		end_col,
		true
	)
	_ribbon.points = PackedVector2Array([_dir * len_reach, _dir * (len_reach * 0.52), Vector2.ZERO])
	add_child(_ribbon)

	var perp := _dir.orthogonal() * 7.5
	_secondary_ribbon = ProceduralTextures.create_tapered_trail(
		6.0,
		Color(0.65, 0.95, 1.0, 0.6),
		Color(0.66, 0.33, 0.97, 0.0),
		true
	)
	_secondary_ribbon.points = PackedVector2Array([_dir * len_reach + perp, _dir * (len_reach * 0.45) - perp, Vector2.ZERO])
	add_child(_secondary_ribbon)

	var wake := ProceduralTextures.create_burst_particles({
		"amount": 30 if _is_reset else 22,
		"lifetime": 0.40,
		"direction": -_dir,
		"spread": 38.0,
		"min_speed": 75.0,
		"max_speed": 225.0 if _is_reset else 185.0,
		"color_start": primary_col,
		"color_end": end_col,
		"min_scale": 0.35,
		"max_scale": 0.85 if _is_reset else 0.70,
	})
	wake.position = _dir * 75.0
	add_child(wake)
	wake.emitting = true


func _process(delta: float) -> void:
	_elapsed += delta
	var a := clampf(1.0 - (_elapsed / _duration), 0.0, 1.0)
	if _ribbon != null:
		_ribbon.modulate.a = a
	if _secondary_ribbon != null:
		_secondary_ribbon.modulate.a = a * 0.85
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var base_alpha := (1.0 - p * p) * (0.92 if _is_reset else 0.82)
	var ang := _dir.angle()
	var afterimage_count := 5 if (_is_reset or _chain >= 1) else 4
	var body_col := Color(0.68, 0.38, 0.98) if _is_reset else Color(0.24, 0.68, 0.98)
	var rim_col := Color("#fde047") if (_is_reset and _chain >= 2) else (Color("#e879f9") if _is_reset else Color("#67e8f9"))

	for i in range(afterimage_count):
		var offset := _dir * (float(i) * (36.0 if not _is_reset else 42.0))
		var fade := base_alpha * (1.0 - float(i) * (0.16 if _is_reset else 0.20))
		var ghost := PackedVector2Array([
			offset + Vector2(18.0, 0.0).rotated(ang),
			offset + Vector2(4.0, -11.5).rotated(ang),
			offset + Vector2(-11.0, -14.0).rotated(ang),
			offset + Vector2(-6.0, 0.0).rotated(ang),
			offset + Vector2(-11.0, 14.0).rotated(ang),
			offset + Vector2(4.0, 11.5).rotated(ang),
		])
		draw_colored_polygon(ghost, Color(body_col.r, body_col.g, body_col.b, fade * 0.48))
		draw_polyline(ghost + PackedVector2Array([ghost[0]]), Color(rim_col.r, rim_col.g, rim_col.b, fade * 0.85), 1.6)
	if _is_reset:
		draw_arc(_dir * 32.0, lerpf(12.0, 56.0, p), 0.0, TAU, 26, Color(rim_col, (1.0 - p) * 0.85), 2.4)
