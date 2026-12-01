extends Node2D

var _elapsed: float = 0.0
var _duration: float = 0.28
var _kind: String = "normal"
var _color: Color = Color("#38bdf8")
var _max_r: float = 24.0


func configure(params: Dictionary) -> void:
	_kind = str(params.get("kind", "normal"))
	match _kind:
		"mark_pop":
			_color = Color("#c084fc")
			_max_r = 56.0
			_duration = 0.36
		"hunter":
			_color = Color("#a855f7")
			_max_r = 30.0
		"rift":
			_color = Color("#22d3ee")
			_max_r = 28.0
		"heal":
			_color = Color("#34d399")
			_max_r = 34.0
		"enemy_hit":
			_color = Color("#fb7185")
			_max_r = 30.0
		"stab":
			_color = Color("#f8fafc")
			_max_r = 26.0
		_:
			_color = Color("#94a3b8")
			_max_r = 20.0


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha := 1.0 - p
	var r := lerpf(6.0, _max_r, p)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 20, Color(_color, alpha), 3.0 * alpha)
	for i in range(6):
		var a := float(i) * (TAU / 6.0) + p * 0.5
		var inner := Vector2.RIGHT.rotated(a) * (r * 0.45)
		var outer := Vector2.RIGHT.rotated(a) * (r * 1.15)
		draw_line(inner, outer, Color(_color, alpha), 2.0)
