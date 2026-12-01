class_name MenuShowcase
extends Node2D

## Living Cyber-Ninja showcase rendered inside the Main Menu right-hand viewport.
## Features rotating cyber-ritual sigils, drifting embers, orbiting Rift Dagger,
## and an idle breathing cyber-ninja silhouette that subtly tracks the cursor.

var _time: float = 0.0
var _aim_angle: float = -0.35
var _embers: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for i in range(28):
		_embers.append({
			"pos": Vector2(_rng.randf_range(80.0, 680.0), _rng.randf_range(60.0, 540.0)),
			"vel": Vector2(_rng.randf_range(-10.0, 14.0), _rng.randf_range(-38.0, -16.0)),
			"size": _rng.randf_range(1.6, 3.6),
			"alpha": _rng.randf_range(0.25, 0.7),
			"cyan": _rng.randf() > 0.35,
		})


func _process(delta: float) -> void:
	_time += delta
	var center := Vector2(390.0, 278.0)
	var mouse_local := get_local_mouse_position()
	var target_dir := (mouse_local - center).normalized()
	if target_dir.length_squared() > 0.01:
		var target_ang := target_dir.angle()
		_aim_angle = MathUtils.move_toward_angle(_aim_angle, target_ang, delta * 3.8)

	for e in _embers:
		e["pos"] += (e["vel"] as Vector2) * delta
		var p: Vector2 = e["pos"]
		if p.y < 30.0:
			p.y = 550.0
			p.x = _rng.randf_range(80.0, 680.0)
			e["pos"] = p
	queue_redraw()


func _draw() -> void:
	var c := Vector2(390.0, 278.0)
	var breath := 1.0 + 0.035 * sin(_time * 2.8)

	# Drifting spectral embers
	for e in _embers:
		var col := Color(0.22, 0.74, 0.97, float(e["alpha"])) if bool(e["cyan"]) else Color(0.66, 0.33, 0.97, float(e["alpha"]))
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

	# Hero Cyber-Ninja Silhouette (scaled 2.4x for crisp showcase presence)
	var sc := 2.45 * breath
	var scarf_sway := sin(_time * 4.2) * 5.0
	var scarf := PackedVector2Array([
		c + Vector2(-10.0, -4.0).rotated(_aim_angle) * sc,
		c + Vector2(-28.0, -10.0 + scarf_sway * 0.4).rotated(_aim_angle) * sc,
		c + Vector2(-38.0, -2.0 + scarf_sway * 0.6).rotated(_aim_angle) * sc,
		c + Vector2(-24.0, 4.0 + scarf_sway * 0.3).rotated(_aim_angle) * sc,
	])
	draw_colored_polygon(scarf, Color(0.42, 0.25, 0.72, 0.55))

	var cloak := PackedVector2Array([
		c + Vector2(20.0, 0.0).rotated(_aim_angle) * sc,
		c + Vector2(-10.0, -15.0).rotated(_aim_angle) * sc,
		c + Vector2(-17.0, -6.0).rotated(_aim_angle) * sc,
		c + Vector2(-12.0, 0.0).rotated(_aim_angle) * sc,
		c + Vector2(-17.0, 6.0).rotated(_aim_angle) * sc,
		c + Vector2(-10.0, 15.0).rotated(_aim_angle) * sc,
	])
	draw_colored_polygon(cloak, Color("#0b1120"))
	draw_polyline(cloak + PackedVector2Array([cloak[0]]), Color("#38bdf8"), 2.4)

	# Cyber-visor glow & energy katana/dagger tip
	var visor_a := c + Vector2(8.0, -5.0).rotated(_aim_angle) * sc
	var visor_b := c + Vector2(11.0, 0.0).rotated(_aim_angle) * sc
	var visor_c := c + Vector2(8.0, 5.0).rotated(_aim_angle) * sc
	draw_line(visor_a, visor_b, Color("#67e8f9"), 3.2)
	draw_line(visor_b, visor_c, Color("#67e8f9"), 3.2)

	var blade_p0 := c + Vector2(11.0, 8.0).rotated(_aim_angle) * sc
	var blade_p1 := c + Vector2(28.0, 4.0).rotated(_aim_angle) * sc
	draw_line(blade_p0, blade_p1, Color("#e2e8f0"), 3.0)
	draw_line(blade_p0, blade_p1, Color(0.22, 0.85, 0.98, 0.5), 6.0)
