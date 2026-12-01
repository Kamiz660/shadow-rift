extends Node2D

## Dimensional blink leave/arrive portal VFX with Line2D warp beam,
## spiraling GPUParticles2D sparks, and Tween-eased shockwave rings.

var _elapsed: float = 0.0
var _duration: float = 0.42
var _phase: String = "arrive"
var _shockwave: bool = false
var _other_pos: Vector2 = Vector2.ZERO
var _warp_line: Line2D = null
var _ring_r: float = 12.0


func configure(params: Dictionary) -> void:
	_phase = str(params.get("phase", "arrive"))
	_shockwave = bool(params.get("shockwave", false))
	if params.has("from"):
		_other_pos = params["from"]
	elif params.has("to"):
		_other_pos = params["to"]

	if _phase == "arrive" and _other_pos != Vector2.ZERO:
		_warp_line = ProceduralTextures.create_tapered_trail(
			8.0,
			Color(0.18, 0.92, 0.98, 0.85),
			Color(0.66, 0.33, 0.97, 0.0),
			true
		)
		_warp_line.points = PackedVector2Array([Vector2.ZERO, to_local(_other_pos)])
		add_child(_warp_line)

	var vortex := ProceduralTextures.create_burst_particles({
		"amount": 28 if _shockwave else 18,
		"lifetime": 0.38,
		"ring_radius": 24.0 if _phase == "leave" else 14.0,
		"min_speed": 60.0,
		"max_speed": 210.0 if _shockwave else 140.0,
		"orbit_velocity": 1.8,
		"color_start": Color(0.22, 0.94, 1.0, 0.95),
		"color_end": Color(0.66, 0.33, 0.97, 0.0),
		"min_scale": 0.30,
		"max_scale": 0.72,
	})
	add_child(vortex)
	vortex.emitting = true

	var target_r := 6.0 if _phase == "leave" else 54.0
	_ring_r = 34.0 if _phase == "leave" else 10.0
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_ring_r", target_r, _duration * 0.9)


func _process(delta: float) -> void:
	_elapsed += delta
	if _warp_line != null:
		_warp_line.modulate.a = clampf(1.0 - (_elapsed / _duration), 0.0, 1.0)
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var p := clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha := 1.0 - p
	draw_arc(Vector2.ZERO, _ring_r, 0.0, TAU, 30, Color(0.13, 0.88, 0.98, alpha), 3.0 * alpha)
	draw_arc(Vector2.ZERO, _ring_r * 0.68, p * 4.5, p * 4.5 + PI * 1.4, 22, Color(0.66, 0.33, 0.97, alpha), 2.2 * alpha)
	if _shockwave:
		var sw_r := lerpf(18.0, 130.0, p)
		draw_arc(Vector2.ZERO, sw_r, 0.0, TAU, 40, Color(0.55, 0.95, 1.0, alpha * 0.85), 4.0 * alpha)
