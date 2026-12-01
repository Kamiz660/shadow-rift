extends Node2D

## Sweeping close-range crescent slash VFX for LMB Melee Slash.
## Makes close-range Melee unmistakable vs ranged High-Action Rifle shots.

var _elapsed: float = 0.0
var _duration: float = 0.22
var _radius: float = 130.0
var _arc_rad: float = deg_to_rad(135.0)
var _dir_angle: float = 0.0
var _col_core: Color = Color(0.95, 0.99, 1.0, 0.96)
var _col_edge: Color = Color(0.13, 0.87, 0.98, 0.85)


func configure(params: Dictionary) -> void:
	var dir: Vector2 = (params.get("dir", Vector2.RIGHT) as Vector2).normalized()
	_dir_angle = dir.angle()
	_radius = float(params.get("radius", 130.0))
	_arc_rad = deg_to_rad(float(params.get("arc_deg", 135.0)))
	var is_crit := bool(params.get("crit", false))
	var is_emp := bool(params.get("empowered", false))

	if is_crit:
		_col_core = Color(1.0, 0.95, 0.72, 0.98)
		_col_edge = Color(0.98, 0.28, 0.42, 0.92)
	elif is_emp:
		_col_core = Color(0.98, 0.92, 1.0, 0.98)
		_col_edge = Color(0.75, 0.45, 0.98, 0.92)

	var arc := ProceduralTextures.create_tapered_trail(
		14.0 if is_crit else 11.0,
		_col_core,
		Color(_col_edge.r, _col_edge.g, _col_edge.b, 0.0),
		true
	)
	var pts := PackedVector2Array()
	var steps := 14
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var a := _dir_angle - _arc_rad * 0.52 + _arc_rad * 1.04 * t
		var r := lerpf(_radius * 0.76, _radius * 0.98, sin(t * PI))
		pts.append(Vector2.RIGHT.rotated(a) * r)
	arc.points = pts
	add_child(arc)

	var sparks := ProceduralTextures.create_burst_particles({
		"amount": 18 if is_crit else 12,
		"lifetime": 0.22,
		"direction": dir,
		"spread": 55.0,
		"min_speed": 90.0,
		"max_speed": 260.0,
		"color_start": _col_core,
		"color_end": Color(_col_edge.r, _col_edge.g, _col_edge.b, 0.0),
		"min_scale": 0.30,
		"max_scale": 0.70,
	})
	sparks.position = dir * (_radius * 0.52)
	add_child(sparks)
	sparks.emitting = true


func _process(delta: float) -> void:
	_elapsed += delta
	var a := clampf(1.0 - (_elapsed / _duration), 0.0, 1.0)
	modulate.a = a
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var sweep_a := 1.0 - p * p
	var half := _arc_rad * 0.5
	var outer := lerpf(_radius * 0.70, _radius, minf(1.0, p * 2.2))
	var inner := outer * 0.52
	var poly := PackedVector2Array()
	var segs := 16
	for i in range(segs + 1):
		var f := float(i) / float(segs)
		var ang := _dir_angle - half + _arc_rad * f
		var blade_r := lerpf(inner, outer, 0.35 + 0.65 * sin(f * PI))
		poly.append(Vector2.RIGHT.rotated(ang) * blade_r)
	for i in range(segs, -1, -1):
		var f := float(i) / float(segs)
		var ang := _dir_angle - half + _arc_rad * f
		poly.append(Vector2.RIGHT.rotated(ang) * (inner * lerpf(0.95, 0.72, sin(f * PI))))
	draw_colored_polygon(poly, Color(_col_edge.r, _col_edge.g, _col_edge.b, sweep_a * 0.24))
	draw_arc(Vector2.ZERO, outer, _dir_angle - half, _dir_angle + half, 20, Color(_col_core.r, _col_core.g, _col_core.b, sweep_a * 0.92), 2.8 * sweep_a)
