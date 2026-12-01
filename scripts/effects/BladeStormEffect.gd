extends Node2D

## Spinning Blade Storm aura attached to the player during Ult.

var radius: float = 140.0
var _spin: float = 0.0
var _pulse: float = 0.0


func configure(p_radius: float, _duration: float) -> void:
	radius = p_radius


func _process(delta: float) -> void:
	_spin += delta * 11.5
	_pulse += delta
	queue_redraw()


func _draw() -> void:
	var pulse_alpha := 0.55 + 0.25 * sin(_pulse * 12.0)
	draw_circle(Vector2.ZERO, radius, Color(0.98, 0.75, 0.14, 0.07))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0.98, 0.75, 0.14, pulse_alpha), 2.6)
	draw_arc(Vector2.ZERO, radius * 0.72, -_spin, -_spin + PI * 1.4, 32, Color(0.13, 0.83, 0.93, 0.65), 2.2)

	var blade_count := 6
	for i in range(blade_count):
		var a := _spin + float(i) * (TAU / float(blade_count))
		var pos := Vector2.RIGHT.rotated(a) * (radius * 0.86)
		var tang := a + PI * 0.5
		var blade := PackedVector2Array([
			pos + Vector2(18.0, 0.0).rotated(tang),
			pos + Vector2(-8.0, -5.5).rotated(tang),
			pos + Vector2(-8.0, 5.5).rotated(tang),
		])
		draw_colored_polygon(blade, Color("#fbbf24"))
		draw_polyline(blade + PackedVector2Array([blade[0]]), Color.WHITE, 1.2)
