class_name EnemyVisuals
extends Node2D

## Pure rendering observer for EnemyBase. Contains zero AI or damage logic.
## Draws silhouettes, facing arrows, red ground telegraphs, HP bars,
## floating Mark indicators above enemies, and optional debug Backstab cones.

var _enemy: EnemyBase = null
var _pulse_time: float = 0.0


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy


func _process(delta: float) -> void:
	_pulse_time += delta


func _draw() -> void:
	if _enemy == null or _enemy.is_dead():
		return

	_draw_telegraph()
	if GameEvents.show_debug_cones and _enemy.balance != null:
		_draw_debug_backstab_cone()
	_draw_backstab_glint()
	_draw_body()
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
		draw_circle(Vector2.ZERO, r * p, Color(0.96, 0.14, 0.25, 0.24))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(1.0, 0.25, 0.35, 0.85), 2.5)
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
		draw_colored_polygon(rect_pts, Color(0.96, 0.14, 0.25, 0.16 + 0.16 * p))
		draw_line(Vector2.ZERO, dir * (length * p), Color(1.0, 0.3, 0.4, 0.9), 2.5)
		draw_polyline(rect_pts + PackedVector2Array([rect_pts[0]]), Color(1.0, 0.25, 0.35, 0.7), 1.6)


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
	var pulse_a := 0.55 + 0.3 * sin(_pulse_time * 10.0)
	var r := _enemy.hurt_radius + 10.0
	draw_arc(Vector2.ZERO, r, rear_ang - 0.75, rear_ang + 0.75, 16, Color(0.98, 0.32, 0.42, pulse_a), 2.8)


func _draw_body() -> void:
	var ang := _enemy.facing_dir.angle()
	var flash := _enemy.hit_flash_timer > 0.0
	var fill := Color.WHITE
	var rim := Color.WHITE
	var poly := PackedVector2Array()

	match _enemy.archetype:
		"melee_hunter":
			fill = Color("#2e1021") if not flash else Color("#ffe4e6")
			rim = Color("#fb7185")
			poly = PackedVector2Array([
				Vector2(19.0, 0.0).rotated(ang),
				Vector2(-12.0, -12.0).rotated(ang),
				Vector2(-6.0, 0.0).rotated(ang),
				Vector2(-12.0, 12.0).rotated(ang),
			])
		"ranged_shooter":
			fill = Color("#1e1b38") if not flash else Color("#ffe4e6")
			rim = Color("#f472b6")
			poly = PackedVector2Array([
				Vector2(15.0, 0.0).rotated(ang),
				Vector2(2.0, -14.0).rotated(ang),
				Vector2(-14.0, -8.0).rotated(ang),
				Vector2(-14.0, 8.0).rotated(ang),
				Vector2(2.0, 14.0).rotated(ang),
			])
		"heavy_guardian":
			var sc := 1.32 if _enemy.is_boss else 1.0
			fill = Color("#271722") if not flash else Color("#fef3c7")
			rim = Color("#fbbf24") if _enemy.is_boss else Color("#f97316")
			for i in range(6):
				var a := ang + float(i) * (TAU / 6.0)
				poly.append(Vector2.RIGHT.rotated(a) * (24.0 * sc))

	draw_colored_polygon(poly, fill)
	draw_polyline(poly + PackedVector2Array([poly[0]]), rim, 2.2)

	# Clear front facing chevron so player always knows where enemy is looking (backstab clarity!)
	var nose := Vector2(12.0 if _enemy.archetype != "heavy_guardian" else 18.0, 0.0).rotated(ang)
	draw_circle(nose, 3.2, Color("#fef08a"))


func _draw_hp_bar() -> void:
	if _enemy.current_health >= _enemy.max_health and not _enemy.is_boss:
		return
	var w := 56.0 if _enemy.is_boss else 36.0
	var h := 5.5 if _enemy.is_boss else 4.0
	var top := Vector2(-w * 0.5, -34.0 if _enemy.is_boss else -28.0)
	var ratio := clampf(_enemy.current_health / maxf(1.0, _enemy.max_health), 0.0, 1.0)
	draw_rect(Rect2(top, Vector2(w, h)), Color(0.05, 0.06, 0.1, 0.85))
	draw_rect(Rect2(top, Vector2(w * ratio, h)), Color("#fbbf24") if _enemy.is_boss else Color("#fb7185"))


func _draw_mark_indicator() -> void:
	if _enemy.mark_system == null or not _enemy.mark_system.is_marked(_enemy):
		return
	var ratio := _enemy.mark_system.get_ratio(_enemy)
	var bob := sin(_pulse_time * 7.0) * 2.5
	var center := Vector2(0.0, (-48.0 if _enemy.is_boss else -40.0) + bob)

	# Floating glowing diamond + remaining timer arc above the marked enemy
	var diamond := PackedVector2Array([
		center + Vector2(0.0, -9.0),
		center + Vector2(7.5, 0.0),
		center + Vector2(0.0, 9.0),
		center + Vector2(-7.5, 0.0),
	])
	draw_colored_polygon(diamond, Color("#c084fc"))
	draw_polyline(diamond + PackedVector2Array([diamond[0]]), Color.WHITE, 1.4)
	draw_arc(center, 12.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 18, Color("#22d3ee"), 2.0)
