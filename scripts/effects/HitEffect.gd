extends Node2D

## Kind-tinted Tween shock ring + GPUParticles2D impact spark burst.

var _elapsed: float = 0.0
var _duration: float = 0.34
var _kind: String = "normal"
var _dir: Vector2 = Vector2.RIGHT
var _color: Color = Color("#38bdf8")
var _max_r: float = 24.0
var _cur_r: float = 6.0


func configure(params: Dictionary) -> void:
	_kind = str(params.get("kind", "normal"))
	var raw_dir: Variant = params.get("dir", Vector2.RIGHT)
	var vec2_dir: Vector2 = raw_dir if raw_dir is Vector2 else (Vector2(raw_dir.x, raw_dir.y) if raw_dir is Vector3 else Vector2.RIGHT)
	_dir = vec2_dir.normalized() if vec2_dir.length_squared() > 0.0001 else Vector2.RIGHT
	var p_count := 12
	var spread_deg := 180.0
	var p_dir: Vector2 = Vector2.RIGHT
	var min_spd := 65.0
	var grav := Vector2.ZERO
	match _kind:
		"mark_pop":
			_color = Color("#c084fc")
			_max_r = 62.0
			_duration = 0.42
			p_count = 26
		"hunter", "hunter_pierce":
			_color = Color("#38bdf8")
			_max_r = 40.0
			_duration = 0.30
			p_count = 22
			spread_deg = 32.0
			p_dir = _dir
			min_spd = 175.0
		"rift":
			_color = Color("#22d3ee")
			_max_r = 30.0
			p_count = 16
		"heal":
			_color = Color("#34d399")
			_max_r = 36.0
			grav = Vector2(0.0, -80.0)
			p_count = 18
		"enemy_hit":
			_color = Color("#fb7185")
			_max_r = 32.0
			p_count = 16
		"stab":
			_color = Color("#f8fafc")
			_max_r = 28.0
			p_count = 14
		_:
			_color = Color("#94a3b8")
			_max_r = 22.0
			p_count = 10

	var burst := ProceduralTextures.create_burst_particles({
		"amount": p_count,
		"lifetime": _duration * 0.9,
		"spread": spread_deg,
		"direction": p_dir,
		"min_speed": min_spd,
		"max_speed": maxf(min_spd + 90.0, _max_r * 5.6),
		"gravity": grav,
		"color_start": Color(_color.r, _color.g, _color.b, 0.95),
		"color_end": Color(_color.r, _color.g, _color.b, 0.0),
		"min_scale": 0.28,
		"max_scale": 0.65,
	})
	add_child(burst)
	burst.emitting = true

	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_cur_r", _max_r, _duration * 0.85)


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha := 1.0 - p
	draw_arc(Vector2.ZERO, _cur_r, 0.0, TAU, 24, Color(_color, alpha * 0.9), 3.0 * alpha)
	if _kind == "mark_pop":
		draw_arc(Vector2.ZERO, _cur_r * 0.62, p * 3.0, p * 3.0 + PI * 1.4, 18, Color(0.13, 0.88, 0.98, alpha), 2.4 * alpha)
	elif _kind == "hunter_pierce":
		var tip := _dir * (_cur_r * 0.95)
		var w_a := tip - _dir.rotated(0.58) * (_cur_r * 0.65)
		var w_b := tip - _dir.rotated(-0.58) * (_cur_r * 0.65)
		draw_line(w_a, tip, Color(0.85, 0.98, 1.0, alpha), 2.8 * alpha)
		draw_line(w_b, tip, Color(0.85, 0.98, 1.0, alpha), 2.8 * alpha)
		draw_line(-_dir * 8.0, tip * 1.15, Color("#a855f7", alpha), 2.0 * alpha)
