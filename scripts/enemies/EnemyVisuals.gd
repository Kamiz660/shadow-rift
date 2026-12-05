class_name EnemyVisuals
extends Node2D

## Pure code-driven rendering observer for EnemyBase. Zero AI or damage math.
## Features:
## - Color-contrast ground telegraphs (zero inner charge-up lines) + body core heat-up.
## - Exaggerated distinct silhouettes across Stalker, Sniper, Void Cleaver, Juggernaut, & Boss.
## - Optional skin synchronization matching GameEvents.player_skin (when GameEvents.sync_enemy_skins is true).

var _enemy: EnemyBase = null
var _pulse_time: float = 0.0
var _dissolve_progress: float = 0.0
var _is_dissolving: bool = false

var _body_layer: _EnemyBodyCanvas = null
var _cloak_poly: Polygon2D = null
var _body_mat: ShaderMaterial = null
var _holo_mat: ShaderMaterial = null
var _ronin_mat: ShaderMaterial = null
var _add_mat: CanvasItemMaterial = null
var _thruster_glow: Sprite2D = null


func _ready() -> void:
	var cell_noise := ProceduralTextures.get_cellular_noise_texture(256, 202)
	var perlin_noise := ProceduralTextures.get_perlin_noise_texture(256, 303)

	_body_mat = ShaderMaterial.new()
	_body_mat.shader = preload("res://assets/shaders/enemy_dissolve_flash.gdshader")
	_body_mat.set_shader_parameter("noise_tex", cell_noise)

	_holo_mat = ShaderMaterial.new()
	_holo_mat.shader = preload("res://assets/shaders/skin_hologram.gdshader")
	_holo_mat.set_shader_parameter("noise_tex", perlin_noise)

	_ronin_mat = ShaderMaterial.new()
	_ronin_mat.shader = preload("res://assets/shaders/skin_void_ronin.gdshader")
	_ronin_mat.set_shader_parameter("noise_tex", perlin_noise)
	_ronin_mat.set_shader_parameter("cloak_base", Color(0.08, 0.04, 0.10, 1.0))
	_ronin_mat.set_shader_parameter("cloak_vein", Color(0.75, 0.16, 0.42, 1.0))
	_ronin_mat.set_shader_parameter("hem_glow", Color(0.98, 0.36, 0.48, 1.0))

	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_cloak_poly = Polygon2D.new()
	_cloak_poly.name = "EnemyRoninCloak"
	_cloak_poly.texture = perlin_noise
	_cloak_poly.material = _ronin_mat
	_cloak_poly.color = Color.WHITE
	_cloak_poly.visible = false
	_cloak_poly.z_index = -1
	add_child(_cloak_poly)

	_body_layer = _EnemyBodyCanvas.new(self)
	_body_layer.name = "ConstructBody"
	_body_layer.material = _body_mat
	add_child(_body_layer)

	_thruster_glow = Sprite2D.new()
	_thruster_glow.name = "CoreAura"
	_thruster_glow.texture = ProceduralTextures.get_soft_disc_texture(64)
	_thruster_glow.material = _add_mat
	_thruster_glow.scale = Vector2(0.75, 0.75)
	_thruster_glow.z_index = -1
	add_child(_thruster_glow)

	if not GameEvents.dev_settings_changed.is_connected(_apply_enemy_skin_style):
		GameEvents.dev_settings_changed.connect(_apply_enemy_skin_style)
	_apply_enemy_skin_style()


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
				_thruster_glow.scale = Vector2(0.78, 0.78)
			"void_cleaver":
				_thruster_glow.modulate = Color(0.96, 0.25, 0.37, 0.28)
				_thruster_glow.scale = Vector2(0.95, 0.95)
			"heavy_guardian":
				var g_col := Color(0.98, 0.75, 0.14, 0.38) if _enemy.is_boss else Color(0.98, 0.45, 0.12, 0.26)
				_thruster_glow.modulate = g_col
				var s := 1.55 if _enemy.is_boss else 1.02
				_thruster_glow.scale = Vector2(s, s)
	_apply_enemy_skin_style()


func _get_synced_skin() -> int:
	if not GameEvents.sync_enemy_skins:
		return -1
	return clampi(GameEvents.player_skin, 0, 3)


func _apply_enemy_skin_style() -> void:
	var skin := _get_synced_skin()
	var threat := _get_telegraph_color()
	if _cloak_poly != null:
		_cloak_poly.visible = (skin == GameConfig.PlayerSkin.VOID_RONIN)
		if _cloak_poly.visible:
			var sc := 1.45 if (_enemy != null and _enemy.is_boss) else (1.15 if (_enemy != null and _enemy.archetype == "heavy_guardian") else 0.95)
			_cloak_poly.polygon = PackedVector2Array([
				Vector2(10.0 * sc, 0.0),
				Vector2(-4.0 * sc, -18.0 * sc),
				Vector2(-24.0 * sc, -15.0 * sc),
				Vector2(-17.0 * sc, -4.0 * sc),
				Vector2(-26.0 * sc, 0.0),
				Vector2(-17.0 * sc, 4.0 * sc),
				Vector2(-24.0 * sc, 15.0 * sc),
				Vector2(-4.0 * sc, 18.0 * sc),
			])
	if _body_layer != null:
		if skin == GameConfig.PlayerSkin.SPECTRAL_HOLOGRAM:
			_holo_mat.set_shader_parameter("holo_primary", threat)
			_holo_mat.set_shader_parameter("holo_secondary", Color("#fbbf24") if (_enemy != null and _enemy.is_boss) else Color("#a855f7"))
			_body_layer.material = _holo_mat
		elif skin == GameConfig.PlayerSkin.NEON_WIREFRAME:
			_body_layer.material = _add_mat
		else:
			_body_layer.material = _body_mat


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
	var flash := 1.0 if (_enemy != null and _enemy.hit_flash_timer > 0.0) else 0.0
	var diss := _dissolve_progress if _is_dissolving else 0.0
	for mat in [_body_mat, _holo_mat, _ronin_mat]:
		if mat != null:
			mat.set_shader_parameter("flash_amount", flash)
			mat.set_shader_parameter("dissolve_amount", diss)

	if _enemy != null:
		var j_h := _enemy.visual_jump_height
		if j_h <= 0.001 and not _enemy.telegraph_data.is_empty():
			j_h = float(_enemy.telegraph_data.get("jump_height", 0.0))
		if _body_layer != null:
			_body_layer.position.y = -j_h * 24.0
			var j_s := 1.0 + j_h * 0.18
			_body_layer.scale = Vector2(j_s, j_s) if not _is_dissolving else _body_layer.scale
			_body_layer.queue_redraw()
		if _cloak_poly != null and _cloak_poly.visible:
			_cloak_poly.rotation = _enemy.facing_dir.angle()
			_cloak_poly.position.y = -j_h * 24.0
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

	# Subtle ground drop-shadow beneath construct
	var sh_r := (28.0 if _enemy.is_boss else 22.0) if _enemy.archetype == "heavy_guardian" else 15.0
	draw_circle(Vector2(0.0, 7.0), sh_r, Color(0.02, 0.03, 0.06, 0.52))

	_draw_telegraph()
	if GameEvents.show_debug_cones and _enemy.balance != null:
		_draw_debug_backstab_cone()
	_draw_backstab_glint()
	if _enemy.is_stunned:
		var st_col := Color("#38bdf8").lerp(Color("#fde047"), 0.5 + 0.5 * sin(_pulse_time * 12.0))
		draw_arc(Vector2.ZERO, _enemy.hurt_radius + 8.0, 0.0, TAU, 28, Color(st_col.r, st_col.g, st_col.b, 0.72), 2.2)
		for i in range(3):
			var oa := _pulse_time * 5.2 + float(i) * (TAU / 3.0)
			var star_p := Vector2(cos(oa) * 19.0, -30.0 + sin(oa) * 6.5)
			draw_circle(star_p, 3.2, Color("#fde047"))
			draw_circle(star_p, 1.5, Color.WHITE)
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


func _compute_contrast_style(base_col: Color, p: float, locked: bool = false) -> Dictionary:
	## Replaces inner progress lines with a smooth color-contrast shift:
	## dim cool slate -> vivid threat hue -> bright high-contrast flash right before hit.
	var cool := Color(0.22, 0.26, 0.38, 1.0)
	var mid := base_col
	var hot := base_col.lerp(Color("#fff1f2"), 0.72)
	var fill_col: Color
	if p < 0.78 and not locked:
		var t := clampf(p / 0.78, 0.0, 1.0)
		fill_col = cool.lerp(mid, t)
		fill_col.a = lerpf(0.07, 0.20, t)
	else:
		var peak := clampf((p - 0.78) / 0.22, 0.0, 1.0) if not locked else (0.75 + 0.25 * sin(_pulse_time * 30.0))
		fill_col = mid.lerp(hot, peak)
		fill_col.a = lerpf(0.20, 0.32, clampf(peak, 0.0, 1.0))

	var border_col := base_col.lerp(Color.WHITE, 0.55 if (p >= 0.82 or locked) else p * 0.22)
	border_col.a = lerpf(0.45, 0.95, clampf(p, 0.0, 1.0))
	return {"fill": fill_col, "border": border_col}


func _draw_telegraph() -> void:
	var td := _enemy.telegraph_data
	if td.is_empty():
		return
	var p := clampf(float(td.get("progress", 0.0)), 0.0, 1.0)
	var t_type := str(td.get("type", ""))
	var base_col := _get_telegraph_color()
	var off: Vector2 = td.get("origin_offset", Vector2.ZERO)
	var locked := bool(td.get("locked", false))
	var st := _compute_contrast_style(base_col, p, locked)
	var fill_col: Color = st["fill"]
	var border_col: Color = st["border"]

	if t_type == "circle":
		var r := float(td.get("radius", 120.0))
		draw_circle(off, r, fill_col)
		draw_arc(off, r, 0.0, TAU, 48, border_col, 2.2)

	elif t_type == "line":
		var dir: Vector2 = (td.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var length := float(td.get("length", 200.0))
		var width := float(td.get("width", 24.0))
		var perp := dir.orthogonal() * (width * 0.5)
		var rect_pts := PackedVector2Array([
			off + perp,
			off + dir * length + perp,
			off + dir * length - perp,
			off - perp,
		])
		draw_colored_polygon(rect_pts, fill_col)
		draw_polyline(rect_pts + PackedVector2Array([rect_pts[0]]), border_col, 2.0 if locked else 1.6)

	elif t_type == "arc":
		var dir: Vector2 = (td.get("dir", Vector2.RIGHT) as Vector2).normalized()
		var r := float(td.get("radius", 165.0))
		var half_rad := deg_to_rad(float(td.get("angle_deg", 128.0))) * 0.5
		var base_ang := dir.angle()
		var segs := 26
		var sector := PackedVector2Array([off])
		for i in range(segs + 1):
			var a := base_ang - half_rad + (2.0 * half_rad) * (float(i) / float(segs))
			sector.append(off + Vector2.RIGHT.rotated(a) * r)
		draw_colored_polygon(sector, fill_col)
		draw_polyline(sector + PackedVector2Array([off]), border_col, 2.0)

	elif t_type == "ring":
		var inner_r := float(td.get("inner_radius", 118.0))
		var outer_r := float(td.get("outer_radius", 410.0))
		var segs := 44
		for i in range(segs):
			var a0 := float(i) / float(segs) * TAU
			var a1 := float(i + 1) / float(segs) * TAU
			var quad := PackedVector2Array([
				off + Vector2.RIGHT.rotated(a0) * inner_r,
				off + Vector2.RIGHT.rotated(a0) * outer_r,
				off + Vector2.RIGHT.rotated(a1) * outer_r,
				off + Vector2.RIGHT.rotated(a1) * inner_r,
			])
			draw_colored_polygon(quad, fill_col)
		draw_arc(off, outer_r, 0.0, TAU, 56, border_col, 2.2)
		draw_arc(off, inner_r, 0.0, TAU, 40, Color(0.22, 0.92, 1.0, 0.85), 2.0)

	elif t_type == "cage":
		var base_ang := float(td.get("base_angle", 0.0))
		var half_len := float(td.get("half_len", 520.0))
		var width := float(td.get("width", 34.0))
		for i in range(4):
			var dir := Vector2.RIGHT.rotated(base_ang + float(i) * (PI * 0.25))
			var perp := dir.orthogonal() * (width * 0.5)
			var pts := PackedVector2Array([
				off - dir * half_len + perp,
				off + dir * half_len + perp,
				off + dir * half_len - perp,
				off - dir * half_len - perp,
			])
			draw_colored_polygon(pts, fill_col)
			draw_polyline(pts + PackedVector2Array([pts[0]]), border_col, 1.8 if locked else 1.4)

	elif t_type == "summon":
		var r := float(td.get("radius", 92.0))
		var s_col := _compute_contrast_style(Color("#c084fc"), p, p >= 0.85)
		draw_circle(Vector2.ZERO, r, s_col["fill"])
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, s_col["border"], 2.2)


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
	var w := 64.0 if _enemy.is_boss else 36.0
	var h := 6.0 if _enemy.is_boss else 4.0
	var top := Vector2(-w * 0.5, -40.0 if _enemy.is_boss else -28.0)
	var ratio := clampf(_enemy.current_health / maxf(1.0, _enemy.max_health), 0.0, 1.0)
	draw_rect(Rect2(top, Vector2(w, h)), Color(0.05, 0.06, 0.1, 0.85))
	draw_rect(Rect2(top, Vector2(w * ratio, h)), Color("#fbbf24") if _enemy.is_boss else Color("#fb7185"))


func _draw_mark_indicator() -> void:
	if _enemy.mark_system == null or not _enemy.mark_system.is_marked(_enemy):
		return
	var ratio := _enemy.mark_system.get_ratio(_enemy)
	var bob := sin(_pulse_time * 7.0) * 2.5
	var center := Vector2(0.0, (-54.0 if _enemy.is_boss else -41.0) + bob)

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
		var skin := owner_vis._get_synced_skin()

		match e.archetype:
			"melee_hunter":
				_draw_melee_hunter(ang, t, windup, skin)
			"ranged_shooter":
				_draw_ranged_shooter(ang, t, windup, skin)
			"void_cleaver":
				_draw_void_cleaver(ang, t, windup, skin)
			"heavy_guardian":
				_draw_heavy_guardian(ang, t, windup, e.is_boss, e.current_health <= e.max_health * 0.5, skin, e.is_stunned)

		# Optional skin-matched overlay accents (scarf ribbons or wireframe gyros)
		if skin == GameConfig.PlayerSkin.NEON_WIREFRAME:
			var col := owner_vis._get_telegraph_color()
			var r_gy := 26.0 if e.is_boss else 19.0
			var tilt := 0.52 + 0.35 * sin(t * 2.6)
			var pts := PackedVector2Array()
			for i in range(21):
				var ga := float(i) / 20.0 * TAU
				pts.append(Vector2(cos(ga) * r_gy, sin(ga) * r_gy * tilt).rotated(ang + t * 1.5))
			draw_polyline(pts, Color(col.r, col.g, col.b, 0.72), 1.5)
		elif skin == GameConfig.PlayerSkin.CYBER_NINJA:
			var col := owner_vis._get_telegraph_color()
			var sway := sin(t * 9.0) * 5.0
			var rib := PackedVector2Array([
				Vector2(-10.0, 0.0).rotated(ang),
				Vector2(-20.0, sway * 0.5).rotated(ang),
				Vector2(-28.0, sway).rotated(ang),
			])
			draw_polyline(rib, Color(col.r, col.g, col.b, 0.75), 2.8)

	func _draw_melee_hunter(ang: float, t: float, windup: float, skin: int) -> void:
		var breath := 1.0 + 0.04 * sin(t * 6.5)
		var fin_flare := 1.0 + windup * 0.42
		var wireframe := (skin == GameConfig.PlayerSkin.NEON_WIREFRAME)
		var fill := Color("#2a0e1f")
		var rim := Color("#fb7185").lerp(Color.WHITE, windup * 0.48)

		# Long swept razor mantis claws
		for side in [-1.0, 1.0]:
			var sf: float = float(side)
			var claw := PackedVector2Array([
				Vector2(2.0, sf * 6.5).rotated(ang),
				Vector2(22.0 + windup * 6.0, sf * 13.0 * fin_flare).rotated(ang),
				Vector2(8.0, sf * 3.0).rotated(ang),
			])
			if not wireframe:
				draw_colored_polygon(claw, Color("#5b1739"))
			draw_polyline(claw + PackedVector2Array([claw[0]]), rim, 1.6)

		# Sleek needle-dart assassin chassis
		var hull := PackedVector2Array([
			Vector2(23.5 * breath, 0.0).rotated(ang),
			Vector2(0.0, -7.5).rotated(ang),
			Vector2(-14.5, -13.0).rotated(ang),
			Vector2(-6.0, 0.0).rotated(ang),
			Vector2(-14.5, 13.0).rotated(ang),
			Vector2(0.0, 7.5).rotated(ang),
		])
		if not wireframe:
			draw_colored_polygon(hull, fill)
		draw_polyline(hull + PackedVector2Array([hull[0]]), rim, 2.0)
		draw_circle(Vector2(14.0, 0.0).rotated(ang), 3.0 + windup * 1.4, Color("#fef08a"))

	func _draw_ranged_shooter(ang: float, t: float, windup: float, skin: int) -> void:
		var wireframe := (skin == GameConfig.PlayerSkin.NEON_WIREFRAME)
		var fill := Color("#161436")
		var rim := Color("#f472b6").lerp(Color.WHITE, windup * 0.45)

		# Tall narrow diamond prism
		var hull := PackedVector2Array([
			Vector2(15.0, 0.0).rotated(ang),
			Vector2(-2.0, -14.5).rotated(ang),
			Vector2(-15.0, 0.0).rotated(ang),
			Vector2(-2.0, 14.5).rotated(ang),
		])
		if not wireframe:
			draw_colored_polygon(hull, fill)
		draw_polyline(hull + PackedVector2Array([hull[0]]), rim, 2.0)

		# Twin long forward sniper railgun prongs
		var gap := lerpf(7.5, 3.8, windup)
		for side in [-1.0, 1.0]:
			var sf: float = float(side)
			var rail_start := Vector2(6.0, sf * gap).rotated(ang)
			var rail_end := Vector2(28.0, sf * (gap * 0.65)).rotated(ang)
			draw_line(rail_start, rail_end, rim, 2.5)
		draw_circle(Vector2(10.0, 0.0).rotated(ang), 3.6 + windup * 2.0, Color("#fdf2f8") if windup > 0.7 else Color("#f472b6"))

	func _draw_void_cleaver(ang: float, t: float, windup: float, skin: int) -> void:
		var wireframe := (skin == GameConfig.PlayerSkin.NEON_WIREFRAME)
		var breath := 1.0 + 0.03 * sin(t * 4.5)
		var fill := Color("#230c18")
		var armor := Color("#581834")
		var rim := Color("#f43f5e").lerp(Color.WHITE, windup * 0.48)

		# Broad spiky executioner shoulders
		var torso := PackedVector2Array([
			Vector2(16.0 * breath, 0.0).rotated(ang),
			Vector2(6.0, -18.5).rotated(ang),
			Vector2(-14.0, -16.0).rotated(ang),
			Vector2(-10.0, 0.0).rotated(ang),
			Vector2(-14.0, 16.0).rotated(ang),
			Vector2(6.0, 18.5).rotated(ang),
		])
		if not wireframe:
			draw_colored_polygon(torso, fill)
		draw_polyline(torso + PackedVector2Array([torso[0]]), rim, 2.2)

		var spine := PackedVector2Array([
			Vector2(11.0, 0.0).rotated(ang),
			Vector2(-5.0, -9.5).rotated(ang),
			Vector2(-9.5, 0.0).rotated(ang),
			Vector2(-5.0, 9.5).rotated(ang),
		])
		if not wireframe:
			draw_colored_polygon(spine, armor)
		draw_polyline(spine + PackedVector2Array([spine[0]]), rim, 1.4)

		# Oversized crescent executioner axe that winds far back cleanly
		var blade_ang := ang - 0.50 - windup * 1.35
		var grip := Vector2(7.0, 13.0).rotated(ang)
		var haft_end := grip + Vector2(30.0, 0.0).rotated(blade_ang)
		draw_line(grip, haft_end, Color("#fda4af"), 2.4)
		var axe_head := PackedVector2Array([
			grip + Vector2(18.0, 2.0).rotated(blade_ang),
			grip + Vector2(34.0, -10.0).rotated(blade_ang),
			grip + Vector2(36.0, 8.0).rotated(blade_ang),
			grip + Vector2(20.0, 12.0).rotated(blade_ang),
		])
		if not wireframe:
			draw_colored_polygon(axe_head, Color("#fb7185"))
		draw_polyline(axe_head + PackedVector2Array([axe_head[0]]), Color("#fff1f2"), 1.8)
		draw_circle(Vector2(13.0, 0.0).rotated(ang), 3.4, Color("#fef08a"))

	func _draw_heavy_guardian(ang: float, t: float, windup: float, boss: bool, phase2: bool, skin: int, stunned: bool = false) -> void:
		var wireframe := (skin == GameConfig.PlayerSkin.NEON_WIREFRAME)
		var sc := 1.48 if boss else 1.05
		var fill := Color("#241521") if not boss else Color("#1b0915")
		var armor := Color("#431d25") if not boss else Color("#52132e")
		var rim := ((Color("#f43f5e") if phase2 else Color("#fbbf24")) if boss else (Color("#38bdf8") if stunned else Color("#f97316"))).lerp(Color.WHITE, windup * 0.45)

		# Fortress twin tower shields
		var spread := (1.35 if stunned else 1.0) + windup * 0.24
		for side in [-1.0, 1.0]:
			var sf: float = float(side)
			var sh := PackedVector2Array([
				Vector2(12.0 * sc, sf * 14.0 * sc * spread).rotated(ang),
				Vector2(-6.0 * sc, sf * 25.0 * sc * spread).rotated(ang),
				Vector2(-20.0 * sc, sf * 16.0 * sc * spread).rotated(ang),
				Vector2(-10.0 * sc, sf * 8.0 * sc).rotated(ang),
			])
			if not wireframe:
				draw_colored_polygon(sh, armor)
			draw_polyline(sh + PackedVector2Array([sh[0]]), rim, 2.0)

		# Heavy octagonal bastion core
		var poly := PackedVector2Array()
		for i in range(8):
			var a := ang + float(i) * (TAU / 8.0)
			var r_mod := 23.5 if (i % 2 == 0) else 20.5
			poly.append(Vector2.RIGHT.rotated(a) * (r_mod * sc))
		if not wireframe:
			draw_colored_polygon(poly, fill)
		draw_polyline(poly + PackedVector2Array([poly[0]]), rim, 2.4)

		var reactor_r := (8.0 + 1.5 * sin(t * 4.2) + windup * 3.5) * sc
		draw_circle(Vector2.ZERO, reactor_r, Color(rim.r, rim.g, rim.b, 0.28 + windup * 0.35))
		draw_arc(Vector2.ZERO, reactor_r, 0.0, TAU, 20, rim, 2.0)

		# Exposed flank thruster vents & glowing rear weak-spot core for Tank counterplay
		if not boss:
			var pulse_w := 0.72 + 0.28 * sin(t * 7.5)
			var rear_core := Vector2(-20.5 * sc, 0.0).rotated(ang)
			draw_circle(rear_core, (5.8 if stunned else 4.6) * sc, Color(0.13, 0.88, 0.98, 0.90 * pulse_w))
			draw_circle(rear_core, 2.3 * sc, Color.WHITE)
			for side in [-1.0, 1.0]:
				var vent := Vector2(-1.0 * sc, float(side) * 21.0 * sc).rotated(ang)
				draw_circle(vent, 3.3 * sc, Color(0.98, 0.80, 0.22, 0.85 * pulse_w))

		if boss:
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				var horn := PackedVector2Array([
					Vector2(6.0, sf * 14.0 * sc).rotated(ang),
					Vector2(22.0, sf * 26.0 * sc).rotated(ang),
					Vector2(-2.0, sf * 19.0 * sc).rotated(ang),
				])
				if not wireframe:
					draw_colored_polygon(horn, Color("#fbbf24"))
				draw_polyline(horn + PackedVector2Array([horn[0]]), Color.WHITE, 1.4)
			var spin := t * (2.4 if phase2 else 1.5)
			for i in range(4):
				var ca := spin + float(i) * (TAU / 4.0)
				draw_arc(Vector2.ZERO, 39.0, ca, ca + 0.65, 12, Color("#fbbf24"), 2.6)
				draw_circle(Vector2.RIGHT.rotated(ca + 0.32) * 41.0, 3.2, Color("#f43f5e") if phase2 else Color("#fde047"))

		draw_circle(Vector2(18.5 * sc, 0.0).rotated(ang), 3.6 * sc, Color("#fef08a"))
