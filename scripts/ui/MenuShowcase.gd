class_name MenuShowcase
extends Node2D

## Interactive full-screen background showcase rendered behind the Main Menu controls.
## Features:
##   - Hybrid pulsing cyber-ritual sigil rings around the right-hand Cyber-Ninja
##     (breathing oscillation + heartbeat flares + expanding sonar ripples + radial tick pulses)
##   - Cursor-aimed dagger shooting triggered anywhere outside menu UI cards/buttons,
##     complete with glowing cyan ribbons and crisp pixel sparks on screen borders.

const SHOWCASE_CENTER := Vector2(935.0, 314.0)
const DAGGER_SPEED := 860.0
const FIRE_COOLDOWN := 0.24

var _time: float = 0.0
var _aim_angle: float = -0.35
var _embers: Array[Dictionary] = []
var _pulses: Array[Dictionary] = []
var _projectiles: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _hero_visuals: PlayerVisuals = null

var _sonar_timer: float = 0.4
var _shot_pulse: float = 0.0
var _fire_cd: float = 0.0
var _firing_held: bool = false


func _ready() -> void:
	_rng.randomize()
	for i in range(32):
		_embers.append({
			"pos": Vector2(_rng.randf_range(420.0, 1230.0), _rng.randf_range(50.0, 660.0)),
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


func set_firing_held(held: bool, target_override: Vector2 = Vector2(-1.0, -1.0)) -> void:
	_firing_held = held
	if held and _fire_cd <= 0.0:
		var pos := target_override if target_override.x >= 0.0 else get_local_mouse_position()
		fire_shot(pos)


func fire_shot(target_pos: Vector2) -> void:
	var dir := (target_pos - SHOWCASE_CENTER).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector2.RIGHT.rotated(_aim_angle)
	_aim_angle = dir.angle()
	_fire_cd = FIRE_COOLDOWN
	_shot_pulse = 1.0
	_spawn_sonar_pulse(0.9, true)

	if _hero_visuals != null:
		_hero_visuals.set_visual_state(dir, Vector2.ZERO, false, false, false, 0.0)
		_hero_visuals.trigger_attack_squash()

	var spawn_pos := SHOWCASE_CENTER + dir * 42.0
	_projectiles.append({
		"pos": spawn_pos,
		"vel": dir * DAGGER_SPEED,
		"angle": _aim_angle,
		"trail": PackedVector2Array([spawn_pos, spawn_pos - dir * 10.0]),
	})
	GameEvents.emit_sfx("attack_throw", 0.08)


func _spawn_sonar_pulse(strength: float = 0.7, is_magenta: bool = false) -> void:
	_pulses.append({
		"r": 76.0,
		"max_r": 236.0,
		"life": 0.0,
		"dur": 1.15,
		"strength": strength,
		"magenta": is_magenta,
	})


func _process(delta: float) -> void:
	_time += delta
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_shot_pulse = maxf(0.0, _shot_pulse - delta * 2.6)

	var mouse_local := get_local_mouse_position()
	var target_dir := (mouse_local - SHOWCASE_CENTER).normalized()
	if target_dir.length_squared() > 0.01:
		var target_ang := target_dir.angle()
		_aim_angle = MathUtils.move_toward_angle(_aim_angle, target_ang, delta * 6.5 if _firing_held else delta * 4.0)

	if _firing_held and _fire_cd <= 0.0:
		fire_shot(mouse_local)

	if _hero_visuals != null:
		_hero_visuals.set_visual_state(Vector2.RIGHT.rotated(_aim_angle), Vector2.ZERO, false, false, false, 0.0)

	# Periodic expanding sonar ring
	_sonar_timer -= delta
	if _sonar_timer <= 0.0:
		_sonar_timer = 1.85
		_spawn_sonar_pulse(0.65, false)

	# Embers
	for e in _embers:
		e["pos"] += (e["vel"] as Vector2) * delta
		var p: Vector2 = e["pos"]
		if p.y < 30.0:
			p.y = 690.0
			p.x = _rng.randf_range(420.0, 1230.0)
			e["pos"] = p

	# Expanding sonar ripples
	for i in range(_pulses.size() - 1, -1, -1):
		var pl := _pulses[i]
		pl["life"] = float(pl["life"]) + delta
		var t := float(pl["life"]) / float(pl["dur"])
		if t >= 1.0:
			_pulses.remove_at(i)
		else:
			pl["r"] = lerpf(76.0, float(pl["max_r"]), 1.0 - pow(1.0 - t, 2.2))

	# Active menu projectiles + screen-edge pixel sparks
	for i in range(_projectiles.size() - 1, -1, -1):
		var pr := _projectiles[i]
		var pos: Vector2 = (pr["pos"] as Vector2) + (pr["vel"] as Vector2) * delta
		pr["pos"] = pos
		var trail: PackedVector2Array = pr["trail"]
		trail.insert(0, pos)
		if trail.size() > 9:
			trail.resize(9)
		pr["trail"] = trail

		if pos.x < 8.0 or pos.x > 1272.0 or pos.y < 8.0 or pos.y > 712.0:
			_spawn_border_sparks(pos, -(pr["vel"] as Vector2).normalized())
			_projectiles.remove_at(i)

	# Crisp pixel impact dashes
	for i in range(_sparks.size() - 1, -1, -1):
		var sp := _sparks[i]
		sp["life"] = float(sp["life"]) - delta
		if float(sp["life"]) <= 0.0:
			_sparks.remove_at(i)
		else:
			sp["pos"] = (sp["pos"] as Vector2) + (sp["vel"] as Vector2) * delta
			sp["vel"] = (sp["vel"] as Vector2) * (1.0 - minf(1.0, delta * 4.5))

	queue_redraw()


func _spawn_border_sparks(hit_pos: Vector2, inward_dir: Vector2) -> void:
	var clamped := Vector2(clampf(hit_pos.x, 10.0, 1270.0), clampf(hit_pos.y, 10.0, 710.0))
	for _i in range(7):
		var ang := inward_dir.angle() + _rng.randf_range(-1.1, 1.1)
		var spd := _rng.randf_range(90.0, 260.0)
		var sz := Vector2(float(_rng.randi_range(3, 8)), 3.0)
		var col := Color("#00e5ff") if _rng.randf() < 0.72 else Color("#ff2a6d")
		var life := _rng.randf_range(0.14, 0.28)
		_sparks.append({
			"pos": clamped,
			"vel": Vector2.RIGHT.rotated(ang) * spd,
			"size": sz,
			"col": col,
			"life": life,
			"max_life": life,
		})


func _draw() -> void:
	var c := SHOWCASE_CENTER

	# 1. Drifting spectral embers
	for e in _embers:
		var col := Color(0.0, 0.86, 1.0, float(e["alpha"])) if int(e["kind"]) == 0 else Color(1.0, 0.16, 0.44, float(e["alpha"]) * 0.72)
		draw_circle(e["pos"], float(e["size"]), col)

	# 2. Hybrid pulsing sigil rings (breathing + double-heartbeat + segmented pulse ticks)
	var breathe := sin(_time * 2.1)
	var beat_phase := fmod(_time, 1.45) / 1.45
	var heartbeat := exp(-pow((beat_phase - 0.08) * 14.0, 2.0)) * 0.85 + exp(-pow((beat_phase - 0.22) * 16.0, 2.0)) * 0.65
	var flare := clampf(heartbeat * 0.65 + _shot_pulse * 0.75, 0.0, 1.2)

	var r_outer := 168.0 + breathe * 4.5 + flare * 5.0
	var r_mid := 134.0 - breathe * 3.0 + flare * 3.5
	var r_inner := 98.0 + breathe * 2.5 + flare * 2.5

	draw_circle(c, r_outer, Color(0.05, 0.10, 0.22, 0.26 + flare * 0.08))
	draw_arc(c, r_outer, _time * 0.24, _time * 0.24 + PI * 1.45, 48, Color(0.0, 0.87, 1.0, 0.26 + flare * 0.24), 1.8 + flare * 1.1)
	draw_arc(c, r_mid, -_time * 0.36, -_time * 0.36 + PI * 1.25, 42, Color(0.55, 0.36, 0.98, 0.24 + flare * 0.16), 1.8 + flare * 0.6)
	draw_arc(c, r_inner, _time * 0.52, _time * 0.52 + PI * 1.65, 36, Color(0.28, 0.88, 1.0, 0.32 + flare * 0.22), 1.5 + flare * 0.6)

	# Radially pulsing segmented reactor ticks
	for i in range(12):
		var a := float(i) * (TAU / 12.0) + _time * 0.14
		var wave := 0.5 + 0.5 * sin(_time * 4.2 - float(i) * 0.6)
		var inner_len := r_mid + 6.0 - wave * 5.0
		var outer_len := r_outer - 5.0 + wave * 6.0 + flare * 6.0
		var p0 := c + Vector2.RIGHT.rotated(a) * inner_len
		var p1 := c + Vector2.RIGHT.rotated(a) * outer_len
		var tick_col := Color(0.0, 0.88, 1.0, 0.18 + wave * 0.24 + flare * 0.2) if (i % 4 != 0) else Color(1.0, 0.16, 0.44, 0.20 + wave * 0.25 + flare * 0.18)
		draw_line(p0, p1, tick_col, 1.8)

	# 3. Expanding sonar pulse waves
	for pl in _pulses:
		var t := float(pl["life"]) / float(pl["dur"])
		var alpha := (1.0 - t) * (1.0 - t) * 0.42 * float(pl["strength"])
		var p_col := Color(1.0, 0.18, 0.46, alpha) if bool(pl["magenta"]) else Color(0.0, 0.88, 1.0, alpha)
		draw_arc(c, float(pl["r"]), 0.0, TAU, 56, p_col, 2.2 * (1.0 - t * 0.5))

	# 4. Orbiting spectral Rift Dagger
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

	# 5. Menu thrown projectiles & crisp cyan trails
	for pr in _projectiles:
		var trail: PackedVector2Array = pr["trail"]
		for j in range(trail.size() - 1):
			var w := 4.0 * (1.0 - float(j) / float(trail.size()))
			var a := 0.78 * (1.0 - float(j) / float(trail.size()))
			draw_line(trail[j], trail[j + 1], Color(0.0, 0.88, 1.0, a), maxf(1.0, w))
		var p: Vector2 = pr["pos"]
		var ang: float = float(pr["angle"])
		var blade := PackedVector2Array([
			p + Vector2(16.0, 0.0).rotated(ang),
			p + Vector2(-8.0, -5.5).rotated(ang),
			p + Vector2(-3.0, 0.0).rotated(ang),
			p + Vector2(-8.0, 5.5).rotated(ang),
		])
		draw_colored_polygon(blade, Color("#e0f7ff"))
		draw_polyline(blade + PackedVector2Array([blade[0]]), Color("#00e5ff"), 1.4)

	# 6. Sharp pixel impact dashes on screen bounds
	for sp in _sparks:
		var ratio := clampf(float(sp["life"]) / float(sp["max_life"]), 0.0, 1.0)
		var base_c: Color = sp["col"]
		var p: Vector2 = sp["pos"]
		var sz: Vector2 = sp["size"]
		draw_rect(Rect2(Vector2(roundf(p.x), roundf(p.y)), sz), Color(base_c.r, base_c.g, base_c.b, ratio), true)
