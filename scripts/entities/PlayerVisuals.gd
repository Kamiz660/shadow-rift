class_name PlayerVisuals
extends Node2D

## Code-driven multi-technique hero visual rig separated from Player gameplay logic.
## Shared by both live Player.tscn and MenuShowcase.tscn.
## Supports 4 selectable skins rendered with distinct Godot techniques:
##   0: CYBER_NINJA      - Vector armor + Verlet physics Line2D scarf + dissolve shader
##   1: SPECTRAL_HOLOGRAM - CanvasItem scanline/glitch shader + GPUParticles2D wisps
##   2: VOID_RONIN        - FastNoiseLite textured Polygon2D cloak + arcane shader
##   3: NEON_WIREFRAME    - Additive skeletal geometry + 3D-projected gyro rings

var _facing_dir: Vector2 = Vector2.RIGHT
var _velocity: Vector2 = Vector2.ZERO
var _is_dashing: bool = false
var _is_storm: bool = false
var _is_empowered: bool = false
var _hit_flash: bool = false
var _debug_stab_range: float = 0.0
var _showcase_mode: bool = false
var _spin_angle: float = 0.0
var _spin_tween: Tween = null
var _rifle_recoil: float = 0.0
var _muzzle_flash: float = 0.0
var _melee_swing_flash: float = 0.0
var _hit_flash_alpha: float = 0.0

var _time: float = 0.0
var _skin: int = GameConfig.PlayerSkin.CYBER_NINJA
var _prev_global_pos: Vector2 = Vector2.ZERO
var _scarf_points: PackedVector2Array = PackedVector2Array()

# Rebirth AnimationPlayer + Tween driven state
var rebirth_progress: float = 1.0
var _is_rebirthing: bool = false
var _squash_scale: Vector2 = Vector2.ONE
var _squash_tween: Tween = null

var _body_root: Node2D = null
var _scarf_line: Line2D = null
var _ronin_cloak_poly: Polygon2D = null
var _hero_draw: _HeroCanvasLayer = null
var _additive_draw: _AdditiveCanvasLayer = null
var _rebirth_overlay: _RebirthOverlayLayer = null
var _core_glow: Sprite2D = null
var _rebirth_particles: GPUParticles2D = null
var _aura_particles: GPUParticles2D = null
var _anim_player: AnimationPlayer = null

var _dissolve_mat: ShaderMaterial = null
var _holo_mat: ShaderMaterial = null
var _ronin_mat: ShaderMaterial = null


func _ready() -> void:
	_prev_global_pos = global_position
	_init_scarf_points()
	_build_visual_hierarchy()
	_build_rebirth_animation()
	if not GameEvents.dev_settings_changed.is_connected(_on_settings_changed):
		GameEvents.dev_settings_changed.connect(_on_settings_changed)
	_apply_skin()


func set_showcase_mode(enabled: bool) -> void:
	_showcase_mode = enabled


func set_visual_state(
	facing: Vector2,
	vel: Vector2,
	dashing: bool,
	storm: bool,
	hit_flash: bool,
	debug_range: float,
	empowered: bool = false
) -> void:
	_facing_dir = facing
	_velocity = vel
	_is_dashing = dashing
	_is_storm = storm
	if hit_flash and not _hit_flash:
		_hit_flash_alpha = 1.0
	_hit_flash = hit_flash
	_debug_stab_range = debug_range
	_is_empowered = empowered


func trigger_spin_slash() -> void:
	if _spin_tween != null and _spin_tween.is_valid():
		_spin_tween.kill()
	_spin_angle = 0.0
	_spin_tween = create_tween()
	_spin_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_spin_tween.tween_property(self, "_spin_angle", TAU, 0.24)
	_spin_tween.tween_callback(func() -> void: _spin_angle = 0.0)


func trigger_attack_squash() -> void:
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_scale = Vector2(1.24, 0.82)
	_squash_tween = create_tween()
	_squash_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(self, "_squash_scale", Vector2.ONE, 0.14)


func trigger_rifle_recoil() -> void:
	_rifle_recoil = 1.0
	_muzzle_flash = 1.0
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_scale = Vector2(0.84, 1.15)
	_squash_tween = create_tween()
	_squash_tween.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(self, "_squash_scale", Vector2.ONE, 0.12)


func trigger_melee_swing() -> void:
	_melee_swing_flash = 1.0
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_scale = Vector2(1.20, 0.86)
	_squash_tween = create_tween()
	_squash_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(self, "_squash_scale", Vector2.ONE, 0.16)


func play_rebirth(duration: float = 1.35) -> void:
	_is_rebirthing = true
	rebirth_progress = 0.0
	if _rebirth_particles != null:
		_rebirth_particles.emitting = false
		_rebirth_particles.restart()
		_rebirth_particles.emitting = true
	if _anim_player != null:
		_anim_player.stop()
		_anim_player.speed_scale = 1.0 / maxf(0.15, duration)
		_anim_player.play("rebirth")
	if _squash_tween != null and _squash_tween.is_valid():
		_squash_tween.kill()
	_squash_scale = Vector2(0.75, 1.32)
	_squash_tween = create_tween()
	_squash_tween.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(self, "_squash_scale", Vector2.ONE, clampf(duration * 0.65, 0.35, 1.1))


func _init_scarf_points() -> void:
	_scarf_points.clear()
	for i in range(8):
		_scarf_points.append(Vector2(-float(i) * 5.2, 0.0))


func _build_visual_hierarchy() -> void:
	var noise := ProceduralTextures.get_perlin_noise_texture(256, 404)

	_dissolve_mat = ShaderMaterial.new()
	_dissolve_mat.shader = preload("res://assets/shaders/rebirth_dissolve.gdshader")
	_dissolve_mat.set_shader_parameter("noise_tex", noise)

	_holo_mat = ShaderMaterial.new()
	_holo_mat.shader = preload("res://assets/shaders/skin_hologram.gdshader")
	_holo_mat.set_shader_parameter("noise_tex", noise)

	_ronin_mat = ShaderMaterial.new()
	_ronin_mat.shader = preload("res://assets/shaders/skin_void_ronin.gdshader")
	_ronin_mat.set_shader_parameter("noise_tex", noise)

	# Flowing Verlet scarf behind hero body (Cyber-Ninja signature)
	_scarf_line = Line2D.new()
	_scarf_line.name = "ScarfTrail"
	_scarf_line.width = 10.5
	var w_curve := Curve.new()
	w_curve.add_point(Vector2(0.0, 1.0))
	w_curve.add_point(Vector2(0.45, 0.65))
	w_curve.add_point(Vector2(1.0, 0.12))
	_scarf_line.width_curve = w_curve
	var s_grad := Gradient.new()
	s_grad.colors = PackedColorArray([
		Color(0.13, 0.83, 0.93, 0.92),
		Color(0.51, 0.44, 0.97, 0.72),
		Color(0.42, 0.25, 0.72, 0.0),
	])
	s_grad.offsets = PackedFloat32Array([0.0, 0.48, 1.0])
	_scarf_line.gradient = s_grad
	_scarf_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_scarf_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_scarf_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_scarf_line.points = _scarf_points
	_scarf_line.z_index = -1
	add_child(_scarf_line)

	_body_root = Node2D.new()
	_body_root.name = "BodyRoot"
	add_child(_body_root)

	# Textured procedural cloak Polygon2D for Void Ronin skin
	_ronin_cloak_poly = Polygon2D.new()
	_ronin_cloak_poly.name = "VoidRoninCloak"
	_ronin_cloak_poly.polygon = PackedVector2Array([
		Vector2(8.0, 0.0),
		Vector2(-3.0, -15.5),
		Vector2(-19.0, -13.0),
		Vector2(-14.0, -3.5),
		Vector2(-21.0, 0.0),
		Vector2(-14.0, 3.5),
		Vector2(-19.0, 13.0),
		Vector2(-3.0, 15.5),
	])
	_ronin_cloak_poly.texture = noise
	_ronin_cloak_poly.material = _ronin_mat
	_ronin_cloak_poly.color = Color.WHITE
	_ronin_cloak_poly.visible = false
	_body_root.add_child(_ronin_cloak_poly)

	_hero_draw = _HeroCanvasLayer.new(self)
	_hero_draw.name = "HeroVectorLayer"
	_hero_draw.material = _dissolve_mat
	_body_root.add_child(_hero_draw)

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_core_glow = Sprite2D.new()
	_core_glow.name = "CoreGlow"
	_core_glow.texture = ProceduralTextures.get_soft_disc_texture(64)
	_core_glow.material = add_mat
	_core_glow.scale = Vector2(0.7, 0.7)
	_core_glow.modulate = Color(0.13, 0.83, 0.93, 0.25)
	_core_glow.z_index = -1
	_body_root.add_child(_core_glow)

	_additive_draw = _AdditiveCanvasLayer.new(self)
	_additive_draw.name = "AdditiveAccentLayer"
	_additive_draw.material = add_mat
	_body_root.add_child(_additive_draw)

	_rebirth_overlay = _RebirthOverlayLayer.new(self)
	_rebirth_overlay.name = "RebirthOverlay"
	_rebirth_overlay.z_index = 4
	add_child(_rebirth_overlay)

	# Ambient skin/storm particles (GPUParticles2D)
	var aura_mat := ParticleProcessMaterial.new()
	aura_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	aura_mat.emission_ring_radius = 16.0
	aura_mat.emission_ring_inner_radius = 10.0
	aura_mat.emission_ring_height = 0.0
	aura_mat.direction = Vector3(0.0, -1.0, 0.0)
	aura_mat.spread = 45.0
	aura_mat.initial_velocity_min = 14.0
	aura_mat.initial_velocity_max = 36.0
	aura_mat.gravity = Vector3(0.0, -18.0, 0.0)
	aura_mat.scale_min = 0.18
	aura_mat.scale_max = 0.42
	aura_mat.color_ramp = _build_fade_ramp(Color(0.22, 0.92, 1.0, 0.85), Color(0.65, 0.35, 0.98, 0.0))

	_aura_particles = GPUParticles2D.new()
	_aura_particles.name = "SkinAuraParticles"
	_aura_particles.amount = 16
	_aura_particles.lifetime = 0.65
	_aura_particles.emitting = false
	_aura_particles.texture = ProceduralTextures.get_spark_streak_texture()
	_aura_particles.material = add_mat
	_aura_particles.process_material = aura_mat
	add_child(_aura_particles)

	# Rebirth burst particles (GPUParticles2D replacing old CPUParticles2D)
	var reb_mat := ParticleProcessMaterial.new()
	reb_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	reb_mat.emission_sphere_radius = 28.0
	reb_mat.direction = Vector3(0.0, -1.0, 0.0)
	reb_mat.spread = 180.0
	reb_mat.initial_velocity_min = 38.0
	reb_mat.initial_velocity_max = 115.0
	reb_mat.gravity = Vector3(0.0, -55.0, 0.0)
	reb_mat.scale_min = 0.35
	reb_mat.scale_max = 0.85
	reb_mat.color_ramp = _build_fade_ramp(Color(0.28, 0.94, 1.0, 0.95), Color(0.66, 0.33, 0.97, 0.0))

	_rebirth_particles = GPUParticles2D.new()
	_rebirth_particles.name = "RebirthParticles"
	_rebirth_particles.amount = 42
	_rebirth_particles.lifetime = 0.85
	_rebirth_particles.one_shot = true
	_rebirth_particles.explosiveness = 0.72
	_rebirth_particles.emitting = false
	_rebirth_particles.texture = ProceduralTextures.get_spark_streak_texture()
	_rebirth_particles.material = add_mat
	_rebirth_particles.process_material = reb_mat
	add_child(_rebirth_particles)


func _build_rebirth_animation() -> void:
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "RebirthAnimPlayer"
	add_child(_anim_player)

	var anim := Animation.new()
	anim.length = 1.0
	var track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, NodePath(".:rebirth_progress"))
	anim.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
	anim.track_insert_key(track, 0.0, 0.0)
	anim.track_insert_key(track, 0.78, 0.88)
	anim.track_insert_key(track, 1.0, 1.0)

	var lib := AnimationLibrary.new()
	lib.add_animation("rebirth", anim)
	_anim_player.add_animation_library("", lib)
	_anim_player.animation_finished.connect(func(_name: StringName) -> void:
		_is_rebirthing = false
		rebirth_progress = 1.0
	)


func _build_fade_ramp(c_start: Color, c_end: Color) -> GradientTexture1D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([c_start, c_end])
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex


func _on_settings_changed() -> void:
	_apply_skin()


func _apply_skin() -> void:
	_skin = clampi(GameEvents.player_skin, 0, 3)
	if _scarf_line != null:
		_scarf_line.visible = (_skin == GameConfig.PlayerSkin.CYBER_NINJA)
	if _ronin_cloak_poly != null:
		_ronin_cloak_poly.visible = (_skin == GameConfig.PlayerSkin.VOID_RONIN)
	if _hero_draw != null:
		match _skin:
			GameConfig.PlayerSkin.SPECTRAL_HOLOGRAM:
				_hero_draw.material = _holo_mat
			_:
				_hero_draw.material = _dissolve_mat
	if _core_glow != null:
		if _skin == GameConfig.PlayerSkin.NEON_WIREFRAME:
			_core_glow.scale = Vector2(0.95, 0.95)
		elif _skin == GameConfig.PlayerSkin.VOID_RONIN:
			_core_glow.scale = Vector2(0.82, 0.82)
		else:
			_core_glow.scale = Vector2(0.65, 0.65)


func _process(delta: float) -> void:
	_time += delta
	_rifle_recoil = maxf(0.0, _rifle_recoil - delta * 8.5)
	_muzzle_flash = maxf(0.0, _muzzle_flash - delta * 14.0)
	_melee_swing_flash = maxf(0.0, _melee_swing_flash - delta * 5.2)
	_hit_flash_alpha = maxf(0.0, _hit_flash_alpha - delta * 5.8)
	_update_scarf_physics(delta)
	_update_transforms_and_shaders()
	_hero_draw.queue_redraw()
	_additive_draw.queue_redraw()
	_rebirth_overlay.queue_redraw()
	queue_redraw()


func _update_scarf_physics(delta: float) -> void:
	if _scarf_line == null:
		return
	var current_gpos := global_position
	var move_delta := current_gpos - _prev_global_pos
	_prev_global_pos = current_gpos

	if _showcase_mode or move_delta.length() > 90.0:
		# Reset large blink jumps cleanly
		if move_delta.length() > 90.0:
			_init_scarf_points()
		move_delta = Vector2.ZERO

	var safe_facing := _facing_dir.normalized() if _facing_dir.length_squared() > 0.001 else Vector2.RIGHT
	var neck := -safe_facing * 8.0
	_scarf_points[0] = neck
	var wind_dir := -safe_facing
	if _velocity.length_squared() > 25.0 and not _showcase_mode:
		wind_dir = (-_velocity.normalized() * 0.72 + wind_dir * 0.28).normalized()
	elif _showcase_mode:
		wind_dir = (Vector2(-1.0, 0.15) * 0.5 + wind_dir * 0.5).normalized()
	var perp := Vector2(-wind_dir.y, wind_dir.x)
	var seg_len := 5.2

	for i in range(1, _scarf_points.size()):
		var pt := _scarf_points[i] - move_delta
		var flutter := sin(_time * 8.5 - float(i) * 0.85) * (2.6 + float(i) * 0.55)
		pt += (wind_dir * 62.0 + perp * flutter * 8.0) * delta
		var prev := _scarf_points[i - 1]
		var diff := pt - prev
		var d := diff.length()
		if d > 0.001:
			pt = prev + (diff / d) * seg_len
		_scarf_points[i] = pt

	_scarf_line.points = _scarf_points


func _update_transforms_and_shaders() -> void:
	var breath := 1.0 + 0.032 * sin(_time * 4.2)
	var speed_ratio := clampf(_velocity.length() / 240.0, 0.0, 1.0)
	var dash_stretch := Vector2(1.28, 0.78) if _is_dashing else Vector2(1.0 + speed_ratio * 0.06, 1.0 - speed_ratio * 0.04)

	if _body_root != null:
		_body_root.rotation = _facing_dir.angle() + _spin_angle
		_body_root.scale = dash_stretch * _squash_scale * Vector2(breath, breath)
		_body_root.modulate.a = 0.62 if _is_dashing else 1.0

	var dissolve := 0.0
	if _is_rebirthing:
		dissolve = clampf(1.0 - smoothstep(0.05, 0.78, rebirth_progress), 0.0, 0.88)
	var flash := maxf(1.0 if _hit_flash else 0.0, _hit_flash_alpha)

	for mat in [_dissolve_mat, _holo_mat, _ronin_mat]:
		mat.set_shader_parameter("dissolve_amount", dissolve)
		mat.set_shader_parameter("flash_amount", flash)

	if _aura_particles != null:
		_aura_particles.emitting = (_skin == GameConfig.PlayerSkin.SPECTRAL_HOLOGRAM) or _is_storm

	if _core_glow != null:
		var glow_col := Color("#22d3ee")
		if _is_storm:
			glow_col = Color("#fbbf24")
		elif _is_empowered:
			glow_col = Color("#c084fc")
		elif _skin == GameConfig.PlayerSkin.VOID_RONIN:
			glow_col = Color("#c084fc")
		glow_col.a = 0.24 + (0.14 if _is_storm else (0.18 if _is_empowered else 0.0))
		_core_glow.modulate = glow_col


func _draw() -> void:
	# Subtle ground drop-shadow anchored under silhouette
	draw_circle(Vector2(0.0, 7.0), 14.5, Color(0.02, 0.03, 0.06, 0.52))
	if _is_empowered:
		var er := 21.0 + 2.5 * sin(_time * 12.0)
		draw_arc(Vector2.ZERO, er, -_time * 5.0, -_time * 5.0 + PI * 1.4, 24, Color(0.75, 0.52, 0.98, 0.9), 2.3)
		draw_arc(Vector2.ZERO, er * 0.85, _time * 4.0, _time * 4.0 + PI, 18, Color(0.98, 0.85, 0.28, 0.85), 1.8)
	if _is_storm:
		var rot := _time * 4.5
		for i in range(3):
			var a := rot + float(i) * (TAU / 3.0)
			draw_arc(Vector2.ZERO, 24.5, a, a + 1.25, 18, Color(0.98, 0.75, 0.14, 0.85), 2.4)
	if not _showcase_mode and GameEvents.show_debug_cones and _debug_stab_range > 0.0:
		draw_arc(Vector2.ZERO, _debug_stab_range, 0.0, TAU, 48, Color(0.22, 0.74, 0.97, 0.25), 1.2)
	if _hit_flash_alpha > 0.02:
		var ring_r := lerpf(28.0, 15.0, _hit_flash_alpha)
		draw_circle(Vector2.ZERO, 15.5, Color(1.0, 1.0, 1.0, _hit_flash_alpha * 0.58))
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, _hit_flash_alpha * 0.92), 2.4)


# ---------------------------------------------------------------------------
# Sub-layer renderers sharing PlayerVisuals state
# ---------------------------------------------------------------------------

class _HeroCanvasLayer extends Node2D:
	var owner_vis: PlayerVisuals

	func _init(p_owner: PlayerVisuals) -> void:
		owner_vis = p_owner

	func _draw() -> void:
		if owner_vis == null:
			return
		var skin := owner_vis._skin
		var is_storm := owner_vis._is_storm
		var is_dash := owner_vis._is_dashing
		var t := owner_vis._time
		var rim := Color("#22d3ee") if not is_storm else Color("#fbbf24")

		match skin:
			GameConfig.PlayerSkin.CYBER_NINJA:
				_draw_cyber_ninja(rim, is_dash)
			GameConfig.PlayerSkin.SPECTRAL_HOLOGRAM:
				_draw_spectral_hologram(rim, t)
			GameConfig.PlayerSkin.VOID_RONIN:
				_draw_void_ronin_head(rim)
			GameConfig.PlayerSkin.NEON_WIREFRAME:
				_draw_wireframe_core()

	func _draw_cyber_ninja(rim: Color, is_dash: bool) -> void:
		var body_dark := Color("#0d1526") if not is_dash else Color("#1e3a5f")
		var armor_mid := Color("#1e293b")
		# Layered cloak shoulders + tapered cowl
		var cloak := PackedVector2Array([
			Vector2(18.5, 0.0),
			Vector2(5.0, -11.0),
			Vector2(-9.5, -14.5),
			Vector2(-15.5, -5.5),
			Vector2(-11.0, 0.0),
			Vector2(-15.5, 5.5),
			Vector2(-9.5, 14.5),
			Vector2(5.0, 11.0),
		])
		draw_colored_polygon(cloak, body_dark)
		draw_polyline(cloak + PackedVector2Array([cloak[0]]), rim, 1.9)

		# Inner chest plate + beveled shoulder pauldrons
		var plate := PackedVector2Array([
			Vector2(12.0, 0.0),
			Vector2(1.0, -7.5),
			Vector2(-8.0, -6.5),
			Vector2(-6.0, 0.0),
			Vector2(-8.0, 6.5),
			Vector2(1.0, 7.5),
		])
		draw_colored_polygon(plate, armor_mid)
		draw_line(Vector2(-3.0, -10.5), Vector2(4.0, -7.0), rim, 1.5)
		draw_line(Vector2(-3.0, 10.5), Vector2(4.0, 7.0), rim, 1.5)

		# Hood apex + glowing visor eyes + high-action rifle barrel with recoil kick
		draw_circle(Vector2(-1.0, 0.0), 6.2, Color("#0f172a"))
		draw_arc(Vector2(-1.0, 0.0), 6.2, -1.1, 1.1, 12, Color(rim, 0.65), 1.3)
		draw_circle(Vector2(6.5, -3.2), 1.8, Color("#67e8f9"))
		draw_circle(Vector2(6.5, 3.2), 1.8, Color("#67e8f9"))
		var kick := -5.5 * owner_vis._rifle_recoil
		if owner_vis._melee_swing_flash > 0.05:
			var mf := owner_vis._melee_swing_flash
			draw_arc(Vector2(6.0, 0.0), 22.0, -1.1, 1.1, 16, Color(0.92, 0.98, 1.0, mf * 0.9), 3.4 * mf)
		draw_rect(Rect2(Vector2(5.0 + kick, 3.5), Vector2(13.0, 4.2)), Color("#334155"))
		draw_line(Vector2(10.0 + kick, 5.5), Vector2(26.5 + kick, 4.2), Color("#e2e8f0"), 2.6)
		draw_line(Vector2(13.0 + kick, 4.2), Vector2(24.5 + kick, 3.3), rim, 1.2)

	func _draw_spectral_hologram(rim: Color, t: float) -> void:
		var pulse := 0.8 + 0.2 * sin(t * 6.0)
		var hull := PackedVector2Array([
			Vector2(20.0, 0.0),
			Vector2(2.0, -13.0),
			Vector2(-12.0, -16.0),
			Vector2(-7.0, -5.0),
			Vector2(-16.0, 0.0),
			Vector2(-7.0, 5.0),
			Vector2(-12.0, 16.0),
			Vector2(2.0, 13.0),
		])
		draw_colored_polygon(hull, Color(0.08, 0.24, 0.36, 0.72))
		draw_polyline(hull + PackedVector2Array([hull[0]]), Color(rim, 0.95 * pulse), 2.1)
		draw_arc(Vector2.ZERO, 8.5, 0.0, TAU, 20, Color(0.66, 0.33, 0.97, 0.85), 1.6)
		draw_line(Vector2(10.0, 0.0), Vector2(24.0, 0.0), Color("#e0f2fe"), 2.2)

	func _draw_void_ronin_head(rim: Color) -> void:
		# Iconic layered conical Kasa brim + crimson-violet eye gleam + curved katana
		var kasa := PackedVector2Array([
			Vector2(11.0, 0.0),
			Vector2(4.0, -12.5),
			Vector2(-7.5, -13.5),
			Vector2(-11.5, 0.0),
			Vector2(-7.5, 13.5),
			Vector2(4.0, 12.5),
		])
		draw_colored_polygon(kasa, Color("#120d1d"))
		draw_polyline(kasa + PackedVector2Array([kasa[0]]), Color("#a855f7"), 2.0)
		draw_circle(Vector2(-1.0, 0.0), 4.6, Color("#2e1065"))
		draw_line(Vector2(4.5, -4.5), Vector2(8.5, -1.5), rim, 2.0)
		draw_line(Vector2(4.5, 4.5), Vector2(8.5, 1.5), rim, 2.0)
		# Curved energy katana swept forward-right
		draw_line(Vector2(8.0, 7.5), Vector2(24.0, 1.5), Color("#f5d0fe"), 2.4)

	func _draw_wireframe_core() -> void:
		# Dark minimal anchor inside additive wireframe lines
		var core := PackedVector2Array([
			Vector2(14.0, 0.0),
			Vector2(-6.0, -9.0),
			Vector2(-10.0, 0.0),
			Vector2(-6.0, 9.0),
		])
		draw_colored_polygon(core, Color("#040711"))


class _AdditiveCanvasLayer extends Node2D:
	var owner_vis: PlayerVisuals

	func _init(p_owner: PlayerVisuals) -> void:
		owner_vis = p_owner

	func _draw() -> void:
		if owner_vis == null:
			return
		var skin := owner_vis._skin
		var t := owner_vis._time
		var is_storm := owner_vis._is_storm
		var col_a := Color("#22d3ee") if not is_storm else Color("#fbbf24")
		var col_b := Color("#818cf8") if not is_storm else Color("#f43f5e")
		var reb_alpha := clampf(smoothstep(0.1, 0.85, owner_vis.rebirth_progress), 0.25, 1.0) if owner_vis._is_rebirthing else 1.0

		match skin:
			GameConfig.PlayerSkin.CYBER_NINJA:
				var kick := -5.5 * owner_vis._rifle_recoil
				draw_line(Vector2(11.0 + kick, 5.2), Vector2(26.5 + kick, 4.2), Color(col_a, 0.45 * reb_alpha), 3.6)
			GameConfig.PlayerSkin.SPECTRAL_HOLOGRAM:
				# Holographic targeting wings
				var spin := t * 2.6
				draw_arc(Vector2.ZERO, 17.5, spin, spin + 1.1, 12, Color(col_a, 0.55 * reb_alpha), 1.8)
				draw_arc(Vector2.ZERO, 17.5, spin + PI, spin + PI + 1.1, 12, Color(col_b, 0.55 * reb_alpha), 1.8)
			GameConfig.PlayerSkin.VOID_RONIN:
				draw_line(Vector2(8.0, 7.5), Vector2(24.0, 1.5), Color(0.75, 0.52, 0.98, 0.65 * reb_alpha), 4.8)
			GameConfig.PlayerSkin.NEON_WIREFRAME:
				_draw_wireframe_rig(t, col_a, col_b, reb_alpha)

		if owner_vis._muzzle_flash > 0.05:
			var f := owner_vis._muzzle_flash
			var muzzle := Vector2(27.0 - 4.0 * owner_vis._rifle_recoil, 4.0)
			draw_circle(muzzle, 6.5 * f, Color(0.22, 0.92, 1.0, 0.72 * f))
			draw_line(muzzle, muzzle + Vector2(15.0 * f, 0.0), Color(1.0, 0.98, 0.85, 0.95 * f), 3.2 * f)
			draw_line(muzzle, muzzle + Vector2(8.0 * f, -5.0 * f), Color(col_a, 0.8 * f), 1.8)
			draw_line(muzzle, muzzle + Vector2(8.0 * f, 5.0 * f), Color(col_a, 0.8 * f), 1.8)

	func _draw_wireframe_rig(t: float, col_a: Color, col_b: Color, alpha: float) -> void:
		# Primary razor skeletal hull
		var hull := PackedVector2Array([
			Vector2(19.5, 0.0),
			Vector2(-7.0, -14.0),
			Vector2(-15.0, -5.0),
			Vector2(-10.0, 0.0),
			Vector2(-15.0, 5.0),
			Vector2(-7.0, 14.0),
			Vector2(19.5, 0.0),
		])
		draw_polyline(hull, Color(col_a, 0.92 * alpha), 2.1)
		draw_line(Vector2(19.5, 0.0), Vector2(-10.0, 0.0), Color(col_b, 0.72 * alpha), 1.5)
		draw_line(Vector2(5.0, -7.5), Vector2(-8.0, 8.5), Color(col_a, 0.48 * alpha), 1.2)
		draw_line(Vector2(5.0, 7.5), Vector2(-8.0, -8.5), Color(col_a, 0.48 * alpha), 1.2)

		# 3D-tilted gyroscopic orbital ring
		var tilt := 0.55 + 0.35 * sin(t * 2.4)
		var pts := PackedVector2Array()
		for i in range(21):
			var a := float(i) / 20.0 * TAU
			var p := Vector2(cos(a) * 18.0, sin(a) * 18.0 * tilt).rotated(t * 1.4)
			pts.append(p)
		draw_polyline(pts, Color(col_b, 0.68 * alpha), 1.5)

		# Twin orbiting prism nodes
		for k_v in [0.0, PI]:
			var k: float = float(k_v)
			var oa: float = t * 3.1 + k
			var node_pos := Vector2(cos(oa) * 18.0, sin(oa) * 11.0)
			draw_circle(node_pos, 2.8, Color(col_a, 0.9 * alpha))


class _RebirthOverlayLayer extends Node2D:
	var owner_vis: PlayerVisuals

	func _init(p_owner: PlayerVisuals) -> void:
		owner_vis = p_owner

	func _draw() -> void:
		if owner_vis == null or not owner_vis._is_rebirthing:
			return
		var p := clampf(owner_vis.rebirth_progress, 0.0, 1.0)
		var ring_r := lerpf(62.0, 18.0, p)
		var rot := p * TAU * 1.65

		draw_arc(Vector2.ZERO, ring_r, rot, rot + PI * 1.4, 32, Color(0.13, 0.88, 0.98, (1.0 - p * 0.65) * 0.9), 2.6)
		draw_arc(Vector2.ZERO, ring_r * 0.72, -rot * 1.3, -rot * 1.3 + PI * 1.5, 28, Color(0.66, 0.33, 0.97, (1.0 - p * 0.6) * 0.85), 2.1)

		var beam_w := lerpf(38.0, 4.0, p)
		var beam_h := lerpf(104.0, 16.0, p)
		draw_rect(Rect2(Vector2(-beam_w * 0.5, -beam_h), Vector2(beam_w, beam_h + 12.0)), Color(0.18, 0.88, 0.98, (1.0 - p) * 0.34))

		if p > 0.80:
			var bp := (p - 0.80) / 0.20
			draw_arc(Vector2.ZERO, lerpf(16.0, 68.0, bp), 0.0, TAU, 32, Color(0.58, 0.96, 1.0, (1.0 - bp) * 0.9), 3.2)
