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
			"void_cleaver":
				_thruster_glow.modulate = Color(0.96, 0.25, 0.37, 0.28)
				_thruster_glow.scale = Vector2(0.92, 0.92)
			"heavy_guardian":
				var g_col := Color(0.98, 0.75, 0.14, 0.36) if _enemy.is_boss else Color(0.98, 0.45, 0.12, 0.25)
				_thruster_glow.modulate = g_col
				var s := 1.45 if _enemy.is_boss else 0.98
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
		var j_h := 0.0
		if _enemy != null and not _enemy.telegraph_data.is_empty():
			j_h = float(_enemy.telegraph_data.get("jump_height", 0.0))
		_body_layer.position.y = -j_h * 20.0
		var j_s := 1.0 + j_h * 0.16
		_body_layer.scale = Vector2(j_s, j_s) if not _is_dissolving else _body_layer.scale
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


func _get_telegraph_color() -> Color:
	if _enemy == null:
		return Color("#fb7185")
	match _enemy.archetype:
		"melee_hunter":
			return Color("#fb7185")
		"ranged_shooter":
			return Color("#f472b6")
		"void_cleaver":
			return Color("#f43f5e")
		"heavy_guardian":
			return Color("#fbbf24") if _enemy.is_boss else Color("#f97316")
		_:
			return Color("#fb7185")


func _draw_telegraph() -> void:
	var td := _enemy.telegraph_data
	if td.is_empty():
		return
	var p := clampf(float(td.get("progress", 0.0)), 0.0, 1.0)
	var t_type := str(td.get("type", ""))
	var base_col := _get_telegraph_color()
	var off: Vector2 = td.get("origin_offset", Vector2.ZERO)

	if t_type == "circle":
		var r := float(td.get("radius", 120.0))
		# Ultra-clean transparent floor wash + sharp border & thin expanding timing ring (keeps hero 100% readable)
		draw_circle(off, r, Color(base_col.r, base_col.g, base_col.b, 0.045))
		draw_arc(off, r, 0.0, TAU, 48, Color(base_col.r, base_col.g, base_col.b, 0.88), 2.4)
		draw_arc(off, r * p, 0.0, TAU, 40, Color(base_col.r, base_col.g, base_col.b, 0.72), 1.8)
	elif t_type == "line":
		var dir: Vector2 = (td.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var length := float(td.get("length", 200.0))
		var width := float(td.get("width", 24.0))
		var locked := bool(td.get("locked", false))
		var perp := dir.orthogonal() * (width * 0.5)
		var rect_pts := PackedVector2Array([
			off + perp,
			off + dir * length + perp,
			off + dir * length - perp,
			off - perp,
		])
		var wash_a := 0.09 if locked else 0.05
		var edge_col := Color("#fff1f2") if (locked and sin(_pulse_time * 32.0) > 0.0) else base_col
		draw_colored_polygon(rect_pts, Color(base_col.r, base_col.g, base_col.b, wash_a))
		draw_polyline(rect_pts + PackedVector2Array([rect_pts[0]]), Color(edge_col.r, edge_col.g, edge_col.b, 0.85 if locked else 0.68), 2.0 if locked else 1.5)
		draw_line(off, off + dir * (length * p), Color(edge_col.r, edge_col.g, edge_col.b, 0.92), 2.4 if locked else 1.9)
	elif t_type == "arc":
		var dir: Vector2 = (td.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var r := float(td.get("radius", 165.0))
		var half_rad := deg_to_rad(float(td.get("angle_deg", 128.0))) * 0.5
		var base_ang := dir.angle()
		var segs := 24
		var sector := PackedVector2Array([off])
		for i in range(segs + 1):
			var a := base_ang - half_rad + (2.0 * half_rad) * (float(i) / float(segs))
			sector.append(off + Vector2.RIGHT.rotated(a) * r)
		if off.length_squared() > 9.0:
			draw_line(Vector2.ZERO, off, Color(base_col.r, base_col.g, base_col.b, 0.65), 1.8)
			draw_circle(off, 4.0, Color(base_col.r, base_col.g, base_col.b, 0.8))
		draw_colored_polygon(sector, Color(base_col.r, base_col.g, base_col.b, 0.055))
		draw_polyline(sector + PackedVector2Array([off]), Color(base_col.r, base_col.g, base_col.b, 0.86), 2.1)
		draw_arc(off, r * p, base_ang - half_rad, base_ang + half_rad, segs, Color(base_col.r, base_col.g, base_col.b, 0.78), 2.0)
	elif t_type == "summon":
		var r := float(td.get("radius", 92.0))
		draw_circle(Vector2.ZERO, r, Color(0.66, 0.25, 0.96, 0.055))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, Color(0.75, 0.45, 1.0, 0.85), 2.2)
		draw_arc(Vector2.ZERO, r * p, _pulse_time * 3.0, _pulse_time * 3.0 + PI * 1.4, 24, Color(0.98, 0.75, 0.14, 0.9), 2.4)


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
			"void_cleaver":
				_draw_void_cleaver(ang, t, windup)
			"heavy_guardian":
				_draw_heavy_guardian(ang, t, windup, e.is_boss, e.current_health <= e.max_health * 0.5)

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

	func _draw_void_cleaver(ang: float, t: float, windup: float) -> void:
		var breath := 1.0 + 0.03 * sin(t * 4.5)
		var fill := Color("#230c18")
		var armor := Color("#45152b")
		var rim := Color("#f43f5e")

		# Broad armored executioner torso & angled pauldrons
		var torso := PackedVector2Array([
			Vector2(17.0 * breath, 0.0).rotated(ang),
			Vector2(5.0, -16.0).rotated(ang),
			Vector2(-15.0, -14.0).rotated(ang),
			Vector2(-11.0, 0.0).rotated(ang),
			Vector2(-15.0, 14.0).rotated(ang),
			Vector2(5.0, 16.0).rotated(ang),
		])
		draw_colored_polygon(torso, fill)
		draw_polyline(torso + PackedVector2Array([torso[0]]), rim, 2.2)

		var crest := PackedVector2Array([
			Vector2(10.0, 0.0).rotated(ang),
			Vector2(-4.0, -9.0).rotated(ang),
			Vector2(-9.0, 0.0).rotated(ang),
			Vector2(-4.0, 9.0).rotated(ang),
		])
		draw_colored_polygon(crest, armor)

		# Heavy curved plasma cleaver cocks back sharply on telegraph windup
		var blade_ang := ang - 0.55 - windup * 1.15
		var hilt := Vector2(6.0, 11.0).rotated(ang)
		var blade_tip := hilt + Vector2(28.0, -4.0).rotated(blade_ang)
		var blade_back := hilt + Vector2(18.0, 8.0).rotated(blade_ang)
		var cleaver := PackedVector2Array([hilt, blade_tip, blade_back])
		draw_colored_polygon(cleaver, Color("#fb7185"))
		draw_polyline(cleaver + PackedVector2Array([hilt]), Color("#fff1f2"), 1.6)
		draw_circle(Vector2(14.0, 0.0).rotated(ang), 3.3, Color("#fef08a"))

	func _draw_heavy_guardian(ang: float, t: float, windup: float, boss: bool, phase2: bool = false) -> void:
		var sc := 1.42 if boss else 1.0
		var fill := Color("#241521") if not boss else Color("#1e0a16")
		var armor := Color("#431d25") if not boss else Color("#4a1228")
		var rim := (Color("#f43f5e") if phase2 else Color("#fbbf24")) if boss else Color("#f97316")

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

		# Malakor Sovereign Crown horns & orbiting pylons
		if boss:
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				var horn := PackedVector2Array([
					Vector2(6.0, sf * 14.0 * sc).rotated(ang),
					Vector2(20.0, sf * 24.0 * sc).rotated(ang),
					Vector2(-2.0, sf * 19.0 * sc).rotated(ang),
				])
				draw_colored_polygon(horn, Color("#fbbf24"))
			var spin := t * (2.2 if phase2 else 1.4)
			for i in range(4):
				var ca := spin + float(i) * (TAU / 4.0)
				draw_arc(Vector2.ZERO, 36.0, ca, ca + 0.65, 12, Color("#fbbf24"), 2.6)
				var p_pos := Vector2.RIGHT.rotated(ca + 0.32) * 38.0
				draw_circle(p_pos, 3.0, Color("#f43f5e") if phase2 else Color("#fde047"))

		# Clear forward facing visor/nose chevron
		draw_circle(Vector2(18.5 * sc, 0.0).rotated(ang), 3.5 * sc, Color("#fef08a"))
