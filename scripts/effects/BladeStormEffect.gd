extends Node2D

## Blade Storm Ultimate whirlwind: Tween entrance pop, rotating Line2D slash
## arcs, orbiting golden GPUParticles2D vortex embers, and procedural outer sigil.

var radius: float = 140.0
var _spin: float = 0.0
var _pulse: float = 0.0
var _arc_node: Node2D = null


func configure(p_radius: float, _duration: float) -> void:
	radius = p_radius
	_build_vortex_layers()
	scale = Vector2(0.2, 0.2)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.24)


func _build_vortex_layers() -> void:
	_arc_node = Node2D.new()
	_arc_node.name = "WhirlwindArcs"
	add_child(_arc_node)

	# 3 sweeping curved Line2D blade ribbons rotating around player
	for i in range(3):
		var trail := ProceduralTextures.create_tapered_trail(
			9.5,
			Color(1.0, 0.84, 0.24, 0.95),
			Color(0.13, 0.88, 0.98, 0.0),
			true
		)
		var pts := PackedVector2Array()
		var base_a := float(i) * (TAU / 3.0)
		var arc_len := 1.45
		for s in range(11):
			var frac := float(s) / 10.0
			var a := base_a - frac * arc_len
			var r_curve := lerpf(radius * 0.90, radius * 0.68, frac)
			pts.append(Vector2.RIGHT.rotated(a) * r_curve)
		trail.points = pts
		_arc_node.add_child(trail)

	# Continuous orbiting golden spark vortex
	var vortex := ProceduralTextures.create_burst_particles({
		"amount": 32,
		"lifetime": 0.65,
		"one_shot": false,
		"explosiveness": 0.0,
		"ring_radius": radius * 0.86,
		"ring_inner_frac": 0.72,
		"min_speed": 18.0,
		"max_speed": 55.0,
		"orbit_velocity": 2.2,
		"color_start": Color(1.0, 0.85, 0.28, 0.95),
		"color_end": Color(0.98, 0.45, 0.15, 0.0),
		"min_scale": 0.35,
		"max_scale": 0.78,
	})
	add_child(vortex)
	vortex.emitting = true


func _process(delta: float) -> void:
	_spin += delta * 11.5
	_pulse += delta
	if _arc_node != null:
		_arc_node.rotation = _spin
	queue_redraw()


func _draw() -> void:
	var pulse_alpha := 0.55 + 0.25 * sin(_pulse * 12.0)
	draw_circle(Vector2.ZERO, radius, Color(0.98, 0.75, 0.14, 0.07))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.98, 0.75, 0.14, pulse_alpha), 2.6)
	draw_arc(Vector2.ZERO, radius * 0.70, -_spin, -_spin + PI * 1.4, 32, Color(0.13, 0.83, 0.93, 0.65), 2.2)

	for i in range(6):
		var a := _spin + float(i) * (TAU / 6.0)
		var pos := Vector2.RIGHT.rotated(a) * (radius * 0.86)
		var tang := a + PI * 0.5
		var blade := PackedVector2Array([
			pos + Vector2(18.0, 0.0).rotated(tang),
			pos + Vector2(-8.0, -5.5).rotated(tang),
			pos + Vector2(-8.0, 5.5).rotated(tang),
		])
		draw_colored_polygon(blade, Color("#fbbf24"))
		draw_polyline(blade + PackedVector2Array([blade[0]]), Color.WHITE, 1.2)
