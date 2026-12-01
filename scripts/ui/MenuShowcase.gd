class_name MenuShowcase
extends Node2D

## Living Cyber-Ninja showcase rendered inside the Main Menu right-hand viewport.
## Features rotating cyber-ritual sigils, drifting embers, orbiting Rift Dagger,
## and an idle breathing cyber-ninja silhouette that subtly tracks the cursor.

var _time: float = 0.0
var _aim_angle: float = -0.35
var _embers: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _hero_visuals: PlayerVisuals = null


const SHOWCASE_CENTER := Vector2(455.0, 290.0)


func _ready() -> void:
	_rng.randomize()
	for i in range(28):
		_embers.append({
			"pos": Vector2(_rng.randf_range(120.0, 720.0), _rng.randf_range(60.0, 540.0)),
			"vel": Vector2(_rng.randf_range(-10.0, 14.0), _rng.randf_range(-38.0, -16.0)),
			"size": _rng.randf_range(1.6, 3.4),
			"alpha": _rng.randf_range(0.22, 0.64),
			"kind": 0 if _rng.randf() > 0.22 else 1,
		})
	_hero_visuals = PlayerVisuals.new()
	_hero_visuals.position = SHOWCASE_CENTER
	_hero_visuals.scale = Vector2(2.45, 2.45)
	_hero_visuals.set_showcase_mode(true)
	add_child(_hero_visuals)


func _process(delta: float) -> void:
	_time += delta
	var mouse_local := get_local_mouse_position()
	var target_dir := (mouse_local - SHOWCASE_CENTER).normalized()
	if target_dir.length_squared() > 0.01:
		var target_ang := target_dir.angle()
		_aim_angle = MathUtils.move_toward_angle(_aim_angle, target_ang, delta * 3.8)

	if _hero_visuals != null:
		_hero_visuals.set_visual_state(Vector2.RIGHT.rotated(_aim_angle), Vector2.ZERO, false, false, false, 0.0)

	for e in _embers:
		e["pos"] += (e["vel"] as Vector2) * delta
		var p: Vector2 = e["pos"]
		if p.y < 30.0:
			p.y = 550.0
			p.x = _rng.randf_range(120.0, 720.0)
			e["pos"] = p
	queue_redraw()


func _draw() -> void:
	var c := SHOWCASE_CENTER

	# Drifting spectral embers (electric cyan + restrained magenta accents)
	for e in _embers:
		var col := Color(0.0, 0.86, 1.0, float(e["alpha"])) if int(e["kind"]) == 0 else Color(1.0, 0.16, 0.44, float(e["alpha"]) * 0.72)
		draw_circle(e["pos"], float(e["size"]), col)

	# Cyber-ritual sigil rings behind character
	draw_circle(c, 168.0, Color(0.06, 0.11, 0.2, 0.28))
	draw_arc(c, 168.0, _time * 0.22, _time * 0.22 + PI * 1.45, 48, Color(0.22, 0.74, 0.97, 0.22), 1.6)
	draw_arc(c, 134.0, -_time * 0.35, -_time * 0.35 + PI * 1.2, 42, Color(0.55, 0.36, 0.96, 0.24), 1.8)
	draw_arc(c, 98.0, _time * 0.5, _time * 0.5 + PI * 1.65, 36, Color(0.4, 0.85, 0.98, 0.28), 1.4)

	# Cyber grid crosshairs & diagonal tick marks
	for i in range(8):
		var a := float(i) * (TAU / 8.0) + _time * 0.12
		var p0 := c + Vector2.RIGHT.rotated(a) * 142.0
		var p1 := c + Vector2.RIGHT.rotated(a) * 162.0
		draw_line(p0, p1, Color(0.22, 0.74, 0.97, 0.25), 1.5)

	# Orbiting spectral Rift Dagger
	var orbit_ang := _time * 1.45
	var dagger_pos := c + Vector2(cos(orbit_ang) * 92.0, sin(orbit_ang) * 58.0)
	var dagger_dir := Vector2(-sin(orbit_ang) * 92.0, cos(orbit_ang) * 58.0).angle()
	for i in range(1, 6):
		var ta := orbit_ang - float(i) * 0.14
		var tp := c + Vector2(cos(ta) * 92.0, sin(ta) * 58.0)
		draw_circle(tp, 3.0 * (1.0 - float(i) * 0.15), Color(0.22, 0.85, 0.98, 0.35 * (1.0 - float(i) * 0.18)))

	var r_dagger := PackedVector2Array([
		dagger_pos + Vector2(18.0, 0.0).rotated(dagger_dir),
		dagger_pos + Vector2(-7.0, -6.5).rotated(dagger_dir),
		dagger_pos + Vector2(-2.0, 0.0).rotated(dagger_dir),
		dagger_pos + Vector2(-7.0, 6.5).rotated(dagger_dir),
	])
	draw_colored_polygon(r_dagger, Color("#22d3ee"))
	draw_polyline(r_dagger + PackedVector2Array([r_dagger[0]]), Color("#e0f2fe"), 1.3)
