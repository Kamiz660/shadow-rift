class_name ArenaEnvironment
extends Node2D

## Code-driven multi-layered arena renderer separated from Arena physics/logic.
## Supports two selectable visual architectures:
##   - Style A: Textured Cyber-Obsidian (NoiseTexture/FastNoiseLite slabs + pulsing conduits)
##   - Style B: Reactive Atmospheric Void (Dual-octave nebula fog + impact ripples)
## Plus outer-perimeter cyber monoliths, radial GL Compatibility glow lights,
## rotating center ritual runes, and subtle GPUParticles2D ambient motes.

const RIPPLE_COUNT := 4

var _area_index: int = 1
var _theme: Dictionary = GameConfig.AREA_THEMES[1]
var _time: float = 0.0
var _pulse_strength: float = 0.0
var _ripples: Array[Vector4] = []
var _ripple_cursor: int = 0
var _arena: Node2D = null

var _outer_void: ColorRect = null
var _floor_rect: ColorRect = null
var _obsidian_mat: ShaderMaterial = null
var _void_mat: ShaderMaterial = null
var _center_glow: Sprite2D = null
var _ambient_motes: GPUParticles2D = null
var _mote_mat: ParticleProcessMaterial = null
var _active_style: int = GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN
var _theme_tween: Tween = null


func _ready() -> void:
	_arena = get_parent() as Node2D
	for i in range(RIPPLE_COUNT):
		_ripples.append(Vector4.ZERO)
	_build_layers()
	if not GameEvents.area_started.is_connected(_on_area_started):
		GameEvents.area_started.connect(_on_area_started)
	if not GameEvents.menu_theme_preview_requested.is_connected(_on_menu_theme_preview_requested):
		GameEvents.menu_theme_preview_requested.connect(_on_menu_theme_preview_requested)
	if not GameEvents.dev_settings_changed.is_connected(_on_dev_settings_changed):
		GameEvents.dev_settings_changed.connect(_on_dev_settings_changed)
	if not GameEvents.vfx_requested.is_connected(_on_vfx_requested):
		GameEvents.vfx_requested.connect(_on_vfx_requested)
	_apply_theme_and_style()


func _build_layers() -> void:
	var r := GameConfig.ARENA_RECT

	# 1. Outer deep abyss frame outside ARENA_RECT
	_outer_void = ColorRect.new()
	_outer_void.name = "OuterVoid"
	_outer_void.position = Vector2.ZERO
	_outer_void.size = GameConfig.VIEWPORT_SIZE
	_outer_void.color = Color("#040509")
	_outer_void.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer_void.z_index = -30
	add_child(_outer_void)

	# 2. Procedural shader materials
	var aspect := Vector2(r.size.x / maxf(1.0, r.size.y), 1.0)
	var perlin := ProceduralTextures.get_perlin_noise_texture(256, 101)
	var cells := ProceduralTextures.get_cellular_noise_texture(256, 202)
	var swirl := ProceduralTextures.get_perlin_noise_texture(256, 307)

	_obsidian_mat = ShaderMaterial.new()
	_obsidian_mat.shader = preload("res://assets/shaders/arena_obsidian.gdshader")
	_obsidian_mat.set_shader_parameter("cell_noise", cells)
	_obsidian_mat.set_shader_parameter("detail_noise", perlin)
	_obsidian_mat.set_shader_parameter("arena_aspect", aspect)

	_void_mat = ShaderMaterial.new()
	_void_mat.shader = preload("res://assets/shaders/arena_void_fog.gdshader")
	_void_mat.set_shader_parameter("fog_noise", swirl)
	_void_mat.set_shader_parameter("detail_noise", perlin)
	_void_mat.set_shader_parameter("arena_aspect", aspect)
	_void_mat.set_shader_parameter("ripples", _ripples)

	_floor_rect = ColorRect.new()
	_floor_rect.name = "FloorSurface"
	_floor_rect.position = r.position
	_floor_rect.size = r.size
	_floor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_floor_rect.z_index = -20
	_floor_rect.material = _obsidian_mat
	add_child(_floor_rect)

	# 3. Additive GradientTexture2D center aura (GL Compatibility safe lighting)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_center_glow = Sprite2D.new()
	_center_glow.name = "CenterAdditiveGlow"
	_center_glow.texture = ProceduralTextures.get_soft_disc_texture(128)
	_center_glow.material = add_mat
	_center_glow.position = r.position + r.size * 0.5
	_center_glow.scale = Vector2(5.4, 3.0)
	_center_glow.modulate = Color(0.13, 0.83, 0.93, 0.14)
	_center_glow.z_index = -15
	add_child(_center_glow)

	# 4. Subtle atmospheric GPUParticles2D floating motes inside ARENA_RECT
	_mote_mat = ParticleProcessMaterial.new()
	_mote_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	_mote_mat.emission_box_extents = Vector3(r.size.x * 0.48, r.size.y * 0.46, 0.0)
	_mote_mat.direction = Vector3(0.15, -1.0, 0.0)
	_mote_mat.spread = 35.0
	_mote_mat.initial_velocity_min = 6.0
	_mote_mat.initial_velocity_max = 18.0
	_mote_mat.gravity = Vector3.ZERO
	_mote_mat.scale_min = 0.08
	_mote_mat.scale_max = 0.22
	var fade_grad := Gradient.new()
	fade_grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 0.35),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	fade_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = fade_grad
	_mote_mat.color_ramp = grad_tex

	_ambient_motes = GPUParticles2D.new()
	_ambient_motes.name = "AmbientMotes"
	_ambient_motes.position = r.position + r.size * 0.5
	_ambient_motes.amount = 28
	_ambient_motes.lifetime = 4.5
	_ambient_motes.preprocess = 2.0
	_ambient_motes.texture = ProceduralTextures.get_soft_disc_texture(32)
	_ambient_motes.material = add_mat
	_ambient_motes.process_material = _mote_mat
	_ambient_motes.z_index = -5
	add_child(_ambient_motes)


func _process(delta: float) -> void:
	_time += delta
	_pulse_strength = maxf(0.0, _pulse_strength - delta * 1.45)

	# Normalized player position in ARENA_RECT for reactive shader aura
	var r := GameConfig.ARENA_RECT
	var p_uv := Vector2(0.5, 0.5)
	if _arena != null and _arena.get("player") != null:
		var p_pos: Vector2 = (_arena.get("player") as Node2D).global_position
		p_uv = Vector2(
			clampf((p_pos.x - r.position.x) / r.size.x, 0.0, 1.0),
			clampf((p_pos.y - r.position.y) / r.size.y, 0.0, 1.0)
		)

	# Advance ripple ages cleanly
	for i in range(RIPPLE_COUNT):
		var rp := _ripples[i]
		if rp.w > 0.001:
			rp.z += delta * 1.15
			if rp.z >= 1.0:
				rp = Vector4.ZERO
			_ripples[i] = rp

	if _active_style == GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN:
		_obsidian_mat.set_shader_parameter("pulse_strength", _pulse_strength)
		_obsidian_mat.set_shader_parameter("player_uv", p_uv)
	else:
		_void_mat.set_shader_parameter("player_uv", p_uv)
		_void_mat.set_shader_parameter("ripples", _ripples)

	if _center_glow != null:
		var accent: Color = _theme.get("accent", Color("#22d3ee"))
		var breathe := 0.11 + 0.03 * sin(_time * 1.8) + _pulse_strength * 0.08
		_center_glow.modulate = Color(accent.r, accent.g, accent.b, breathe)

	queue_redraw()


func _on_area_started(area_index: int, theme: Dictionary) -> void:
	if _theme_tween != null and _theme_tween.is_valid():
		_theme_tween.kill()
	_area_index = area_index
	_theme = theme.duplicate()
	_pulse_strength = 0.85
	_trigger_ripple(GameConfig.ARENA_RECT.position + GameConfig.ARENA_RECT.size * 0.5, 0.8)
	_apply_theme_and_style()


func _on_menu_theme_preview_requested(area_index: int) -> void:
	var target_idx := clampi(area_index, 1, GameConfig.TOTAL_AREAS)
	var target_theme: Dictionary = GameConfig.get_area_theme(target_idx)
	_area_index = target_idx
	_pulse_strength = 0.55
	_trigger_ripple(GameConfig.ARENA_RECT.position + GameConfig.ARENA_RECT.size * 0.5, 0.52)

	var from_floor: Color = _theme.get("floor", Color("#0b0d14"))
	var from_grid: Color = _theme.get("grid", Color("#192033"))
	var from_border: Color = _theme.get("border", Color("#38bdf8"))
	var from_accent: Color = _theme.get("accent", Color("#22d3ee"))

	var to_floor: Color = target_theme.get("floor", from_floor)
	var to_grid: Color = target_theme.get("grid", from_grid)
	var to_border: Color = target_theme.get("border", from_border)
	var to_accent: Color = target_theme.get("accent", from_accent)

	if _theme_tween != null and _theme_tween.is_valid():
		_theme_tween.kill()
	_apply_theme_and_style()

	_theme_tween = create_tween()
	_theme_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_theme_tween.tween_method(func(t: float) -> void:
		_theme = {
			"name": str(target_theme.get("name", "")),
			"floor": from_floor.lerp(to_floor, t),
			"grid": from_grid.lerp(to_grid, t),
			"border": from_border.lerp(to_border, t),
			"accent": from_accent.lerp(to_accent, t),
		}
		_apply_theme_and_style()
	, 0.0, 1.0, 1.65)


func _on_dev_settings_changed() -> void:
	_apply_theme_and_style()


func _on_vfx_requested(effect_name: String, world_pos: Vector2, _params: Dictionary) -> void:
	if effect_name == "teleport" or effect_name == "mark_pop" or effect_name == "backstab_crit":
		_pulse_strength = minf(1.0, _pulse_strength + 0.55)
		_trigger_ripple(world_pos, 0.85 if effect_name == "mark_pop" else 0.65)
	elif effect_name == "dash":
		_trigger_ripple(world_pos, 0.35)


func _trigger_ripple(world_pos: Vector2, strength: float) -> void:
	var r := GameConfig.ARENA_RECT
	var uv := Vector2(
		clampf((world_pos.x - r.position.x) / r.size.x, 0.0, 1.0),
		clampf((world_pos.y - r.position.y) / r.size.y, 0.0, 1.0)
	)
	_ripples[_ripple_cursor] = Vector4(uv.x, uv.y, 0.0, strength)
	_ripple_cursor = (_ripple_cursor + 1) % RIPPLE_COUNT


func _resolve_style() -> int:
	if GameEvents.arena_visual_style == GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN:
		return GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN
	if GameEvents.arena_visual_style == GameConfig.ArenaVisualStyle.STYLE_B_REACTIVE_VOID:
		return GameConfig.ArenaVisualStyle.STYLE_B_REACTIVE_VOID
	# Auto by Area: Areas 1-2 Cyber-Obsidian -> Areas 3-5 Reactive Void
	return GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN if _area_index <= 2 else GameConfig.ArenaVisualStyle.STYLE_B_REACTIVE_VOID


func _apply_theme_and_style() -> void:
	_active_style = _resolve_style()
	var floor_col: Color = _theme.get("floor", Color("#0b0d14"))
	var grid_col: Color = _theme.get("grid", Color("#192033"))
	var border_col: Color = _theme.get("border", Color("#38bdf8"))
	var accent_col: Color = _theme.get("accent", Color("#22d3ee"))

	if _floor_rect != null:
		_floor_rect.material = _obsidian_mat if _active_style == GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN else _void_mat

	for mat in [_obsidian_mat, _void_mat]:
		mat.set_shader_parameter("floor_color", floor_col)
		mat.set_shader_parameter("grid_color", grid_col)
		mat.set_shader_parameter("border_color", border_col)
		mat.set_shader_parameter("accent_color", accent_col)

	if _ambient_motes != null:
		_ambient_motes.modulate = Color(accent_col.r, accent_col.g, accent_col.b, 0.45)

	queue_redraw()


func _draw() -> void:
	var r := GameConfig.ARENA_RECT
	var border_col: Color = _theme.get("border", Color("#38bdf8"))
	var accent_col: Color = _theme.get("accent", Color("#22d3ee"))
	var center := r.position + r.size * 0.5

	# Outer recessed stone/cyber framing outside ARENA_RECT (pure visual silhouette)
	_draw_outer_monoliths(r, border_col, accent_col)

	# Rotating ritual sigil in arena center (low opacity so action pops above it)
	var rot_a := _time * (0.14 if _active_style == GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN else -0.22)
	var rot_b := -_time * 0.28
	var segs := 8 if _active_style == GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN else 12
	for i in range(segs):
		var a0 := rot_a + TAU * float(i) / float(segs)
		var a1 := a0 + (TAU / float(segs)) * 0.58
		draw_arc(center, 114.0, a0, a1, 14, Color(accent_col, 0.14 + _pulse_strength * 0.09), 2.0)
	for i in range(6):
		var b0 := rot_b + TAU * float(i) / 6.0
		var b1 := b0 + (TAU / 6.0) * 0.42
		draw_arc(center, 168.0, b0, b1, 16, Color(border_col, 0.09), 1.6)

	# Style-specific geometric rune vertices
	if _active_style == GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN:
		var oct := PackedVector2Array()
		for i in range(9):
			var ang := rot_a * 0.5 + TAU * float(i) / 8.0
			oct.append(center + Vector2(cos(ang), sin(ang)) * 78.0)
		draw_polyline(oct, Color(border_col, 0.13), 1.4)
	else:
		# Star-shard diamond ring for Style B
		for i in range(4):
			var ang := rot_b + PI * 0.5 * float(i)
			var p1 := center + Vector2(cos(ang), sin(ang)) * 56.0
			var p2 := center + Vector2(cos(ang), sin(ang)) * 96.0
			draw_line(p1, p2, Color(accent_col, 0.16), 1.5)

	# Layered neon perimeter border & reinforced corner brackets
	draw_rect(r.grow(3.0), Color(border_col, 0.14), false, 8.0)
	draw_rect(r, Color(border_col, 0.88), false, 2.2)
	_draw_corner_brackets(r, accent_col)


func _draw_outer_monoliths(r: Rect2, border_col: Color, accent_col: Color) -> void:
	# Side wall pylons in the outer 64px gutters (never entering playable ARENA_RECT)
	var pylon_fill := Color("#0a0e18")
	var pylon_trim := Color(border_col, 0.35)
	var glow_trim := Color(accent_col, 0.55)

	for side_x_v in [r.position.x - 18.0, r.position.x + r.size.x + 18.0]:
		var side_x: float = float(side_x_v)
		var dir_in := 1.0 if side_x < r.position.x else -1.0
		for frac_v in [0.22, 0.5, 0.78]:
			var frac: float = float(frac_v)
			var cy: float = r.position.y + r.size.y * frac
			var poly := PackedVector2Array([
				Vector2(side_x - dir_in * 14.0, cy - 34.0),
				Vector2(side_x + dir_in * 6.0, cy - 22.0),
				Vector2(side_x + dir_in * 6.0, cy + 22.0),
				Vector2(side_x - dir_in * 14.0, cy + 34.0),
			])
			draw_colored_polygon(poly, pylon_fill)
			draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), pylon_trim, 1.3)
			draw_line(
				Vector2(side_x + dir_in * 2.0, cy - 14.0),
				Vector2(side_x + dir_in * 2.0, cy + 14.0),
				glow_trim,
				2.4
			)

	# Top conduit bar segments in y = 16..42 (above ARENA_RECT y=54)
	for frac_v in [0.25, 0.75]:
		var frac: float = float(frac_v)
		var cx: float = r.position.x + r.size.x * frac
		var top_bar := PackedVector2Array([
			Vector2(cx - 88.0, r.position.y - 22.0),
			Vector2(cx + 88.0, r.position.y - 22.0),
			Vector2(cx + 72.0, r.position.y - 8.0),
			Vector2(cx - 72.0, r.position.y - 8.0),
		])
		draw_colored_polygon(top_bar, pylon_fill)
		draw_polyline(PackedVector2Array([top_bar[0], top_bar[1], top_bar[2], top_bar[3], top_bar[0]]), pylon_trim, 1.2)
		draw_line(Vector2(cx - 48.0, r.position.y - 11.0), Vector2(cx + 48.0, r.position.y - 11.0), glow_trim, 2.0)


func _draw_corner_brackets(r: Rect2, accent_col: Color) -> void:
	var arm := 26.0
	var b_col := Color(accent_col, 0.95)
	var corners := [
		[r.position, Vector2.RIGHT, Vector2.DOWN],
		[Vector2(r.position.x + r.size.x, r.position.y), Vector2.LEFT, Vector2.DOWN],
		[Vector2(r.position.x, r.position.y + r.size.y), Vector2.RIGHT, Vector2.UP],
		[r.position + r.size, Vector2.LEFT, Vector2.UP],
	]
	for c in corners:
		var origin: Vector2 = c[0]
		var dx: Vector2 = c[1]
		var dy: Vector2 = c[2]
		draw_polyline(PackedVector2Array([
			origin + dy * arm,
			origin,
			origin + dx * arm,
		]), b_col, 3.0)
