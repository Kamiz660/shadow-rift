class_name ReticleOverlay
extends Node2D

## Crisp minimal tactical crosshair drawn at mouse cursor during active combat.

var active: bool = false
var _pulse: float = 0.0


func _process(delta: float) -> void:
	if active:
		_pulse = maxf(0.0, _pulse - delta * 4.0)
		global_position = get_global_mouse_position()
		queue_redraw()
	elif visible:
		visible = false


func set_active(enabled: bool) -> void:
	active = enabled
	visible = enabled


func trigger_pulse() -> void:
	_pulse = 1.0


func _draw() -> void:
	if not active:
		return
	var r := 10.0 + _pulse * 4.0
	var col := Color(0.88, 0.94, 1.0, 0.78)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 20, Color(col, 0.35), 1.4)
	draw_circle(Vector2.ZERO, 2.0, col)
	var gap := 5.0
	var tip := r + 4.0
	draw_line(Vector2(-tip, 0), Vector2(-gap, 0), col, 1.6)
	draw_line(Vector2(gap, 0), Vector2(tip, 0), col, 1.6)
	draw_line(Vector2(0, -tip), Vector2(0, -gap), col, 1.6)
	draw_line(Vector2(0, gap), Vector2(0, tip), col, 1.6)
