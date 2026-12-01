extends Node2D

## 360-degree spinning blade arrival slash VFX when blinking to Rift Dagger.

var _radius: float = 120.0
var _elapsed: float = 0.0
var _duration: float = 0.34
var _spin_node: Node2D = null
var _shockwave: bool = false


func configure(params: Dictionary) -> void:
	_radius = float(params.get("radius", 120.0))
	_shockwave = bool(params.get("shockwave", false))
	_spin_node = Node2D.new()
	add_child(_spin_node)

	# Dual curved 180-deg blade sweep ribbons rotating a full circle
	for i in range(2):
		var arc := ProceduralTextures.create_tapered_trail(
			11.0 if not _shockwave else 14.0,
			Color(0.95, 0.99, 1.0, 0.96),
			Color(0.13, 0.83, 0.93, 0.0),
			true
		)
		var pts := PackedVector2Array()
		var base_a := float(i) * PI
		for s in range(14):
			var f := float(s) / 13.0
			var a := base_a - f * (PI * 1.15)
			var r := lerpf(_radius * 0.95, _radius * 0.58, f)
			pts.append(Vector2.RIGHT.rotated(a) * r)
		arc.points = pts
		_spin_node.add_child(arc)

	var sparks := ProceduralTextures.create_burst_particles({
		"amount": 28 if _shockwave else 20,
		"lifetime": 0.32,
		"ring_radius": _radius * 0.72,
		"min_speed": 80.0,
		"max_speed": 220.0,
		"orbit_velocity": 2.4,
		"color_start": Color(0.55, 0.97, 1.0, 0.95),
		"color_end": Color(0.13, 0.65, 0.95, 0.0),
		"min_scale": 0.35,
		"max_scale": 0.78,
	})
	add_child(sparks)
	sparks.emitting = true

	scale = Vector2(0.45, 0.45)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.16)
	tw.parallel().tween_property(_spin_node, "rotation", TAU * 1.15, _duration)


func _process(delta: float) -> void:
	_elapsed += delta
	if _spin_node != null:
		_spin_node.modulate.a = clampf(1.0 - (_elapsed / _duration), 0.0, 1.0)
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha := 1.0 - p * p
	var r := lerpf(_radius * 0.5, _radius, minf(1.0, p * 1.6))
	draw_circle(Vector2.ZERO, r, Color(0.13, 0.83, 0.93, alpha * 0.08))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, Color(0.22, 0.92, 1.0, alpha * 0.85), 2.8 * alpha)
