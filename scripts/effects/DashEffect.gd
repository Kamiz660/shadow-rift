extends Node2D

## Clean behind-only Shadow Dash vector line effect.
## Renders strictly between start_pos -> current/end_pos (never projects in front
## of the player or past walls), so chained dashes draw sharp glowing lines across the map.

var _elapsed: float = 0.0
var _duration: float = 0.72
var _fade_started: bool = false
var _dash_id: int = -1
var _start_pos: Vector2 = Vector2.ZERO
var _end_pos: Vector2 = Vector2.ZERO
var _is_reset: bool = false
var _chain: int = 0
var _dir: Vector2 = Vector2.RIGHT

var _glow_line: Line2D = null
var _core_line: Line2D = null


func configure(params: Dictionary) -> void:
	_start_pos = params.get("start", global_position)
	_end_pos = params.get("end", _start_pos)
	_dir = (params.get("dir", Vector2.RIGHT) as Vector2).normalized()
	_dash_id = int(params.get("dash_id", -1))
	_is_reset = bool(params.get("is_reset", false))
	_chain = int(params.get("chain", 0))
	global_position = _start_pos

	if not GameEvents.dash_trail_updated.is_connected(_on_dash_trail_updated):
		GameEvents.dash_trail_updated.connect(_on_dash_trail_updated)

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	_glow_line = Line2D.new()
	_glow_line.width = 11.0
	_glow_line.material = add_mat
	_glow_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_glow_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_glow_line)

	_core_line = Line2D.new()
	_core_line.width = 3.2
	_core_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_core_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	add_child(_core_line)

	_refresh_line_colors()
	_sync_line_points()


func _on_dash_trail_updated(dash_id: int, end_pos: Vector2, is_reset: bool, chain: int, finished: bool) -> void:
	if dash_id != _dash_id:
		return
	_end_pos = end_pos
	if _end_pos.distance_squared_to(_start_pos) > 4.0:
		_dir = (_end_pos - _start_pos).normalized()
	_is_reset = is_reset or _is_reset
	_chain = maxi(_chain, chain)
	if finished:
		_fade_started = true
	_refresh_line_colors()
	_sync_line_points()


func _refresh_line_colors() -> void:
	var core_col := Color("#e0f2fe")
	var glow_col := Color(0.18, 0.85, 0.98, 0.48)
	if _is_reset:
		core_col = Color("#fef08a") if _chain >= 2 else Color("#f5d0fe")
		glow_col = Color(0.75, 0.38, 0.98, 0.56)
	if _core_line != null:
		_core_line.default_color = core_col
	if _glow_line != null:
		_glow_line.default_color = glow_col


func _sync_line_points() -> void:
	var local_end := _end_pos - _start_pos
	var pts := PackedVector2Array([Vector2.ZERO, local_end])
	if _core_line != null:
		_core_line.points = pts
	if _glow_line != null:
		_glow_line.points = pts
	queue_redraw()


func _process(delta: float) -> void:
	if not _fade_started and _elapsed > 0.35:
		_fade_started = true
	if _fade_started:
		_elapsed += delta
	else:
		_elapsed += delta * 0.25

	var a := clampf(1.0 - (_elapsed / _duration), 0.0, 1.0)
	if _core_line != null:
		_core_line.modulate.a = a
	if _glow_line != null:
		_glow_line.modulate.a = a
	queue_redraw()
	if _elapsed >= _duration:
		queue_free()


func _draw() -> void:
	var local_end := _end_pos - _start_pos
	var dist := local_end.length()
	if dist < 2.0:
		return
	var a := clampf(1.0 - (_elapsed / _duration), 0.0, 1.0)
	var line_col := Color("#e879f9") if _is_reset else Color("#22d3ee")

	# Clean origin node & subtle faded silhouette marks strictly inside [0.0..0.72 * dist] behind the player
	draw_circle(Vector2.ZERO, 4.0 * a + 1.0, Color(line_col.r, line_col.g, line_col.b, a * 0.7))
	var ang := _dir.angle()
	for frac in [0.18, 0.45]:
		var pos := local_end * float(frac)
		var ghost_a := a * float(frac) * 0.45
		var chevron := PackedVector2Array([
			pos + Vector2(10.0, 0.0).rotated(ang),
			pos + Vector2(-7.0, -7.5).rotated(ang),
			pos + Vector2(-3.0, 0.0).rotated(ang),
			pos + Vector2(-7.0, 7.5).rotated(ang),
		])
		draw_polyline(chevron + PackedVector2Array([chevron[0]]), Color(line_col.r, line_col.g, line_col.b, ghost_a), 1.5)
	if _fade_started:
		draw_circle(local_end, 4.5, Color(line_col.r, line_col.g, line_col.b, a * 0.85))
