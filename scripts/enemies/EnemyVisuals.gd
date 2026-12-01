class_name EnemyVisuals
extends Node2D

## Pure code-driven rendering observer for EnemyBase. Zero AI or damage math.
## Draws articulated multi-part cyber constructs, hit-flash & procedural death
## dissolve shader, red ground telegraphs, rear backstab glints, HP bars,
## and floating Mark diamonds.

var _enemy: EnemyBase = null
var _pulse_time: float = 0.0
var _dissolve_progress: float = 0.0
var _is_dissolving: bool = false

var _body_layer: _EnemyBodyCanvas = null
var _body_mat: ShaderMaterial = null
var _thruster_glow: Sprite2D = null


func _ready() -> void:
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = preload("res://assets/shaders/enemy_dissolve_flash.gdshader")
	_body_mat.set_shader_parameter("noise_tex", ProceduralTextures.get_cellular_noise_texture(256, 202))

	_body_layer = _EnemyBodyCanvas.new(self)
	_body_layer.name = "ConstructBody"
	_body_layer.material = _body_mat
	add_child(_body_layer)

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_thruster_glow = Sprite2D.new()
	_thruster_glow.name = "CoreAura"
	_thruster_glow.texture = ProceduralTextures.get_soft_disc_texture(64)
	_thruster_glow.material = add_mat
	_thruster_glow.scale = Vector2(0.75, 0.75)
	_thruster_glow.z_index = -1
	add_child(_thruster_glow)


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy
	_is_dissolving = false
	_dissolve_progress = 0.0
	if _body_mat != null:
		_body_mat.set_shader_parameter("dissolve_amount", 0.0)
		_body_mat.set_shader_parameter("flash_amount", 0.0)
	if _thruster_glow != null and _enemy != null:
		match _enemy.archetype:
			"melee_hunter":
				_thruster_glow.modulate = Color(0.98, 0.35, 0.45, 0.24)
				_thruster_glow.scale = Vector2(0.72, 0.72)
			"ranged_shooter":
				_thruster_glow.modulate = Color(0.96, 0.45, 0.72, 0.26)
				_thruster_glow.scale = Vector2(0.76, 0.76)
			"heavy_guardian":
				var g_col := Color(0.98, 0.75, 0.14, 0.32) if _enemy.is_boss else Color(0.98, 0.45, 0.12, 0.25)
				_thruster_glow.modulate = g_col
				var s := 1.25 if _enemy.is_boss else 0.98
				_thruster_glow.scale = Vector2(s, s)


func play_death_dissolve(on_complete: Callable) -> void:
	if _is_dissolving:
		return
	_is_dissolving = true
	_dissolve_progress = 0.0
	if _enemy != null and _body_mat != null:
		var edge := Color("#fbbf24") if _enemy.is_boss else Color("#fb7185")
		_body_mat.set_shader_parameter("edge_color", edge)

	var tw := create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "_dissolve_progress", 1.0, 0.24)
	if _body_layer != null:
		tw.parallel().tween_property(_body_layer, "scale", Vector2(1.22, 1.22), 0.24)
	if _thruster_glow != null:
		tw.parallel().tween_property(_thruster_glow, "modulate:a", 0.0, 0.20)
	tw.tween_callback(func() -> void:
		if on_complete.is_valid():
			on_complete.call()
	)


func _process(delta: float) -> void:
	_pulse_time += delta
	if _body_mat != null and _enemy != null:
		var flash := 1.0 if _enemy.hit_flash_timer > 0.0 else 0.0
		_body_mat.set_shader_parameter("flash_amount", flash)
		_body_mat.set_shader_parameter("dissolve_amount", _dissolve_progress if _is_dissolving else 0.0)
	if _body_layer != null:
		_body_layer.queue_redraw()
	queue_redraw()


func _draw() -> void:
	if _enemy == null:
		return
	if _is_dissolving or _enemy.is_dead():
		if _is_dissolving:
			var r := lerpf(16.0, 42.0, _dissolve_progress)
			var col := Color(0.98, 0.75, 0.24, (1.0 - _dissolve_progress) * 0.7) if _enemy.is_boss else Color(0.98, 0.35, 0.48, (1.0 - _dissolve_progress) * 0.65)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, col, 2.2)
		return

	# Subtle shadow drop beneath construct
	var sh_r := (26.0 if _enemy.is_boss else 20.0) if _enemy.archetype == "heavy_guardian" else 15.0
	draw_circle(Vector2(0.0, 7.0), sh_r, Color(0.02, 0.03, 0.06, 0.52))

	_draw_telegraph()
	if GameEvents.show_debug_cones and _enemy.balance != null:
		_draw_debug_backstab_cone()
	_draw_backstab_glint()
	_draw_hp_bar()
	_draw_mark_indicator()
	if _enemy.is_tutorial_dummy:
		draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 36, Color(0.13, 0.83, 0.93, 0.35), 1.6)


func _draw_telegraph() -> void:
	var td := _enemy.telegraph_data
	if td.is_empty():
		return
	var p := clampf(float(td.get("progress", 0.0)), 0.0, 1.0)
	var t_type := str(td.get("type", ""))
	if t_type == "circle":
		var r := float(td.get("radius", 120.0))
		draw_circle(Vector2.ZERO, r, Color(0.96, 0.14, 0.25, 0.14))
		draw_circle(Vector2.ZERO, r * p, Color(0.96, 0.14, 0.25, 0.26))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(1.0, 0.25, 0.35, 0.90), 2.5)
		draw_arc(Vector2.ZERO, r * p, 0.0, TAU, 40, Color(1.0, 0.55, 0.62, 0.72), 1.6)
	elif t_type == "line":
		var dir: Vector2 = (td.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var length := float(td.get("length", 200.0))
		var width := float(td.get("width", 24.0))
		var perp := dir.orthogonal() * (width * 0.5)
		var rect_pts := PackedVector2Array([
			perp,
			dir * length + perp,
			dir * length - perp,
			-perp,
		])
		draw_colored_polygon(rect_pts, Color(0.96, 0.14, 0.25, 0.16 + 0.18 * p))
		draw_line(Vector2.ZERO, dir * (length * p), Color(1.0, 0.35, 0.45, 0.95), 2.8)
		draw_polyline(rect_pts + PackedVector2Array([rect_pts[0]]), Color(1.0, 0.25, 0.35, 0.75), 1.7)


func _draw_debug_backstab_cone() -> void:
	var rear_ang := (-_enemy.facing_dir).angle()
	var half_rad := deg_to_rad(_enemy.balance.backstab_cone_angle_deg) * 0.5
	var r := 78.0
	var pts := PackedVector2Array([Vector2.ZERO])
	for i in range(17):
		var a := rear_ang - half_rad + (2.0 * half_rad) * (float(i) / 16.0)
		pts.append(Vector2.RIGHT.rotated(a) * r)
	draw_colored_polygon(pts, Color(0.98, 0.75, 0.14, 0.16))


func _draw_backstab_glint() -> void:
	if _enemy.balance == null or _enemy.player == null or not is_instance_valid(_enemy.player):
		return
	if _enemy.player.has_method("is_dead") and _enemy.player.is_dead():
		return
	var player_pos := _enemy.player.global_position
	if player_pos.distance_to(_enemy.global_position) > _enemy.balance.normal_stab_range:
		return
	if not VectorUtils.is_in_rear_cone(player_pos, _enemy.global_position, _enemy.facing_dir, _enemy.balance.backstab_cone_angle_deg):
		return
	var rear_ang := (-_enemy.facing_dir).angle()
	var pulse_a := 0.58 + 0.32 * sin(_pulse_time * 10.0)
	var r := _enemy.hurt_radius + 10.0
	draw_arc(Vector2.ZERO, r, rear_ang - 0.75, rear_ang + 0.75, 16, Color(0.98, 0.32, 0.42, pulse_a), 2.8)
	var spark_p := Vector2.RIGHT.rotated(rear_ang) * (r + 3.0)
	draw_circle(spark_p, 2.8, Color(1.0, 0.85, 0.45, pulse_a))


func _draw_hp_bar() -> void:
	if _enemy.current_health >= _enemy.max_health and not _enemy.is_boss:
		return
	var w := 58.0 if _enemy.is_boss else 36.0
	var h := 5.5 if _enemy.is_boss else 4.0
	var top := Vector2(-w * 0.5, -36.0 if _enemy.is_boss else -28.0)
	var ratio := clampf(_enemy.current_health / maxf(1.0, _enemy.max_health), 0.0, 1.0)
	draw_rect(Rect2(top, Vector2(w, h)), Color(0.05, 0.06, 0.1, 0.85))
	draw_rect(Rect2(top, Vector2(w * ratio, h)), Color("#fbbf24") if _enemy.is_boss else Color("#fb7185"))


func _draw_mark_indicator() -> void:
	if _enemy.mark_system == null or not _enemy.mark_system.is_marked(_enemy):
		return
	var ratio := _enemy.mark_system.get_ratio(_enemy)
	var bob := sin(_pulse_time * 7.0) * 2.5
	var center := Vector2(0.0, (-50.0 if _enemy.is_boss else -41.0) + bob)

	var diamond := PackedVector2Array([
		center + Vector2(0.0, -9.0),
		center + Vector2(7.5, 0.0),
		center + Vector2(0.0, 9.0),
		center + Vector2(-7.5, 0.0),
	])
	draw_colored_polygon(diamond, Color("#c084fc"))
	draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color.WHITE, 1.4)
	draw_arc(center, 12.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 18, Color("#22d3ee"), 2.0)


class _EnemyBodyCanvas extends Node2D:
	var owner_vis: EnemyVisuals

	func _init(p_owner: EnemyVisuals) -> void:
		owner_vis = p_owner

	func _draw() -> void:
		if owner_vis == null or owner_vis._enemy == null:
			return
		var e := owner_vis._enemy
		if e.is_dead() and not owner_vis._is_dissolving:
			return

		var ang := e.facing_dir.angle()
		var t := owner_vis._pulse_time
		var windup := 0.0
		if not e.telegraph_data.is_empty():
			windup = clampf(float(e.telegraph_data.get("progress", 0.0)), 0.0, 1.0)

		match e.archetype:
			"melee_hunter":
				_draw_melee_hunter(ang, t, windup)
			"ranged_shooter":
				_draw_ranged_shooter(ang, t, windup)
			"heavy_guardian":
				_draw_heavy_guardian(ang, t, windup, e.is_boss)

	func _draw_melee_hunter(ang: float, t: float, windup: float) -> void:
		var breath := 1.0 + 0.04 * sin(t * 6.2)
		var fin_flare := 1.0 + windup * 0.38
		var fill := Color("#2a0e1f")
		var plating := Color("#4c1532")
		var rim := Color("#fb7185")

		# Articulated rear wing fins that flare when charging a lunge
		for side in [-1.0, 1.0]:
			var s_f: float = float(side)
			var wing := PackedVector2Array([
				Vector2(-2.0, s_f * 7.0).rotated(ang),
				Vector2(-15.0, s_f * 15.5 * fin_flare).rotated(ang),
				Vector2(-11.0, s_f * 4.5).rotated(ang),
			])
			draw_colored_polygon(wing, plating)
			draw_polyline(wing + PackedVector2Array([wing[0]]), rim, 1.5)

		# Sleek delta fuselage + mandible prongs
		var hull := PackedVector2Array([
			Vector2(19.5 * breath, 0.0).rotated(ang),
			Vector2(-2.0, -9.5).rotated(ang),
			Vector2(-12.5, -10.5).rotated(ang),
			Vector2(-6.0, 0.0).rotated(ang),
			Vector2(-12.5, 10.5).rotated(ang),
			Vector2(-2.0, 9.5).rotated(ang),
		])
		draw_colored_polygon(hull, fill)
		draw_polyline(hull + PackedVector2Array([hull[0]]), rim, 2.0)

		# Mandibles + sensor optics + clear forward nose indicator
		draw_line(Vector2(8.0, -5.0).rotated(ang), Vector2(21.5, -2.2).rotated(ang), Color("#fda4af"), 1.8)
		draw_line(Vector2(8.0, 5.0).rotated(ang), Vector2(21.5, 2.2).rotated(ang), Color("#fda4af"), 1.8)
		draw_circle(Vector2(11.5, 0.0).rotated(ang), 3.1, Color("#fef08a"))

	func _draw_ranged_shooter(ang: float, t: float, windup: float) -> void:
		var fill := Color("#1a1634")
		var core_col := Color("#31245b")
		var rim := Color("#f472b6")

		# Main hexagonal floating prism chassis
		var hull := PackedVector2Array([
			Vector2(15.0, 0.0).rotated(ang),
			Vector2(3.0, -13.5).rotated(ang),
			Vector2(-13.5, -8.5).rotated(ang),
			Vector2(-10.0, 0.0).rotated(ang),
			Vector2(-13.5, 8.5).rotated(ang),
			Vector2(3.0, 13.5).rotated(ang),
		])
		draw_colored_polygon(hull, fill)
		draw_polyline(hull + PackedVector2Array([hull[0]]), rim, 2.0)

		# Pulsing plasma core inside frame
		var core_r := 5.2 + 1.0 * sin(t * 5.0) + windup * 2.2
		draw_circle(Vector2.ZERO, core_r, core_col)
		draw_arc(Vector2.ZERO, core_r, 0.0, TAU, 16, Color(0.96, 0.45, 0.72, 0.8), 1.5)

		# Counter-orbiting crystal emitter pods that converge forward on fire telegraph
		var spread := lerpf(0.95, 0.36, windup)
		for side in [-1.0, 1.0]:
			var s_f: float = float(side)
			var orbit_ang: float = ang + s_f * (spread + 0.16 * sin(t * 3.8))
			var pod_pos := Vector2.RIGHT.rotated(orbit_ang) * 19.5
			var pod := PackedVector2Array([
				pod_pos + Vector2(5.5, 0.0).rotated(ang),
				pod_pos + Vector2(-3.0, -3.5).rotated(ang),
				pod_pos + Vector2(-3.0, 3.5).rotated(ang),
			])
			draw_colored_polygon(pod, Color("#f472b6"))
			draw_polyline(pod + PackedVector2Array([pod[0]]), Color("#fdf2f8"), 1.1)

		# Forward barrel sight (nose clarity)
		draw_line(Vector2(9.0, 0.0).rotated(ang), Vector2(18.5, 0.0).rotated(ang), Color("#f9a8d4"), 2.4)
		draw_circle(Vector2(12.5, 0.0).rotated(ang), 3.0, Color("#fef08a"))

	func _draw_heavy_guardian(ang: float, t: float, windup: float, boss: bool) -> void:
		var sc := 1.32 if boss else 1.0
		var fill := Color("#241521") if not boss else Color("#28131d")
		var armor := Color("#431d25") if not boss else Color("#4a1b30")
		var rim := Color("#fbbf24") if boss else Color("#f97316")

		# Twin articulated shoulder shield plates
		var pauldron_spread := 1.0 + windup * 0.25
		for side in [-1.0, 1.0]:
			var s_f: float = float(side)
			var sh := PackedVector2Array([
				Vector2(10.0 * sc, s_f * 13.0 * sc * pauldron_spread).rotated(ang),
				Vector2(-6.0 * sc, s_f * 23.0 * sc * pauldron_spread).rotated(ang),
				Vector2(-18.0 * sc, s_f * 14.0 * sc * pauldron_spread).rotated(ang),
				Vector2(-10.0 * sc, s_f * 8.0 * sc).rotated(ang),
			])
			draw_colored_polygon(sh, armor)
			draw_polyline(sh + PackedVector2Array([sh[0]]), rim, 1.8)

		# Heavy octagonal central bastion
		var poly := PackedVector2Array()
		for i in range(8):
			var a := ang + float(i) * (TAU / 8.0)
			var r_mod := 23.5 if (i % 2 == 0) else 20.5
			poly.append(Vector2.RIGHT.rotated(a) * (r_mod * sc))
		draw_colored_polygon(poly, fill)
		draw_polyline(poly + PackedVector2Array([poly[0]]), rim, 2.3)

		# Pulsing reactor core in center chest
		var reactor_r := (8.0 + 1.5 * sin(t * 4.2) + windup * 3.0) * sc
		draw_circle(Vector2.ZERO, reactor_r, Color(rim.r, rim.g, rim.b, 0.25))
		draw_arc(Vector2.ZERO, reactor_r, 0.0, TAU, 20, rim, 1.8)

		# Boss Sovereign orbiting crown arcs
		if boss:
			var spin := t * 1.4
			for i in range(3):
				var ca := spin + float(i) * (TAU / 3.0)
				draw_arc(Vector2.ZERO, 33.0, ca, ca + 0.85, 14, Color("#fbbf24"), 2.4)

		# Clear forward facing visor/nose chevron
		draw_circle(Vector2(18.5 * sc, 0.0).rotated(ang), 3.5 * sc, Color("#fef08a"))
