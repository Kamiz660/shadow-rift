extends Node2D

var _elapsed: float = 0.0
var _duration: float = 0.38
var _phase: String = "arrive"
var _shockwave: bool = false
var _other_pos: Vector2 = Vector2.ZERO


func configure(params: Dictionary) -> void:
	_phase = str(params.get("phase", "arrive"))
	_shockwave = bool(params.get("shockwave", false))
	if params.has("from"):
		_other_pos = params["from"]
	elif params.has("to"):
		_other_pos = params["to"]


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha := 1.0 - p
	if _phase == "arrive" and _other_pos != Vector2.ZERO:
		draw_line(Vector2.ZERO, to_local(_other_pos), Color(0.13, 0.83, 0.93, alpha * 0.45), 3.0 * alpha)
	var base_r := lerpf(32.0, 6.0, p) if _phase == "leave" else lerpf(10.0, 52.0, p)
	draw_arc(Vector2.ZERO, base_r, 0.0, TAU, 28, Color(0.13, 0.83, 0.93, alpha), 3.0)
	draw_arc(Vector2.ZERO, base_r * 0.65, p * 4.0, p * 4.0 + PI * 1.4, 20, Color(0.66, 0.33, 0.97, alpha), 2.2)
	if _shockwave:
		var sw_r := lerpf(18.0, 125.0, p)
		draw_arc(Vector2.ZERO, sw_r, 0.0, TAU, 36, Color(0.55, 0.95, 1.0, alpha * 0.8), 4.0 * alpha)
