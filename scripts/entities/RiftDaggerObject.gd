class_name RiftDaggerObject
extends Area2D

## Skill 1 (Rift Dagger) projectile that flies out, sticks into the first hit
## enemy (following them) or sticks into the ground at max range/arena edge,
## and exposes the blink destination when Skill 1 is pressed a second time.

signal expired_without_blink()

enum State { FLYING, STUCK_ENEMY, STUCK_GROUND }

var state: State = State.FLYING
var stuck_enemy: Node2D = null

var _dir: Vector2 = Vector2.RIGHT
var _speed: float = 1050.0
var _max_range: float = 470.0
var _stick_duration: float = 4.2
var _damage: float = 16.0
var _traveled: float = 0.0
var _stick_remaining: float = 0.0
var _pulse_time: float = 0.0
var _local_offset: Vector2 = Vector2.ZERO

var _player: Node2D = null
var _mark_system: MarkSystem = null
var _tether_line: Line2D = null
var _flight_trail: Line2D = null
var _trail_pts: PackedVector2Array = PackedVector2Array()
var _glow_sprite: Sprite2D = null
var _stick_burst: GPUParticles2D = null


func launch(
	dir: Vector2,
	balance: BalanceConfig,
	player: Node2D,
	mark_system: MarkSystem,
	damage: float
) -> void:
	_dir = dir.normalized()
	_speed = balance.rift_dagger_speed
	_max_range = balance.rift_dagger_max_range
	_stick_duration = balance.rift_dagger_stick_duration
	_damage = damage
	_player = player
	_mark_system = mark_system
	rotation = _dir.angle()
	collision_layer = 1 << 3
	collision_mask = 1 << 2


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_flight_trail = ProceduralTextures.create_tapered_trail(6.5, Color(0.13, 0.90, 0.98, 0.85), Color(0.55, 0.35, 0.97, 0.0), true)
	_flight_trail.top_level = true
	_flight_trail.z_index = -1
	add_child(_flight_trail)

	_tether_line = ProceduralTextures.create_tapered_trail(3.2, Color(0.18, 0.92, 0.98, 0.55), Color(0.66, 0.33, 0.97, 0.16), true)
	_tether_line.width_curve = null
	_tether_line.top_level = true
	_tether_line.visible = false
	_tether_line.z_index = -1
	add_child(_tether_line)

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_sprite = Sprite2D.new()
	_glow_sprite.texture = ProceduralTextures.get_soft_disc_texture(64)
	_glow_sprite.material = add_mat
	_glow_sprite.scale = Vector2(0.75, 0.75)
	_glow_sprite.modulate = Color(0.15, 0.88, 0.98, 0.38)
	add_child(_glow_sprite)

	_stick_burst = ProceduralTextures.create_burst_particles({
		"amount": 16,
		"lifetime": 0.35,
		"min_speed": 45.0,
		"max_speed": 145.0,
		"color_start": Color(0.22, 0.94, 1.0, 0.95),
		"color_end": Color(0.66, 0.33, 0.97, 0.0),
		"min_scale": 0.28,
		"max_scale": 0.65,
	})
	add_child(_stick_burst)


func _physics_process(delta: float) -> void:
	_pulse_time += delta
	match state:
		State.FLYING:
			var step := _speed * delta
			var next_pos := global_position + _dir * step
			_traveled += step
			if not GameConfig.ARENA_RECT.grow(-18.0).has_point(next_pos):
				global_position = VectorUtils.clamp_to_rect(next_pos, GameConfig.ARENA_RECT, 22.0)
				_enter_ground_stick()
			else:
				global_position = next_pos
				if _traveled >= _max_range:
					_enter_ground_stick()
		State.STUCK_ENEMY:
			if stuck_enemy == null or not is_instance_valid(stuck_enemy) or (stuck_enemy.has_method("is_dead") and stuck_enemy.is_dead()):
				stuck_enemy = null
				state = State.STUCK_GROUND
			else:
				global_position = stuck_enemy.global_position + _local_offset
			_tick_stick(delta)
		State.STUCK_GROUND:
			_tick_stick(delta)
	_update_visual_lines()
	queue_redraw()


func _update_visual_lines() -> void:
	if state == State.FLYING:
		var updated := PackedVector2Array([global_position])
		for i in range(mini(_trail_pts.size(), 9)):
			updated.append(_trail_pts[i])
		_trail_pts = updated
		if _flight_trail != null:
			_flight_trail.points = _trail_pts
			_flight_trail.visible = true
		if _tether_line != null:
			_tether_line.visible = false
	else:
		if _flight_trail != null:
			_flight_trail.visible = false
		if _tether_line != null and _player != null and is_instance_valid(_player):
			_tether_line.visible = true
			var segs := 11
			var a := global_position
			var b := _player.global_position
			var d := (b - a)
			var perp := Vector2(-d.y, d.x).normalized() if d.length_squared() > 1.0 else Vector2.UP
			var pts := PackedVector2Array()
			for i in range(segs + 1):
				var frac := float(i) / float(segs)
				var base := a.lerp(b, frac)
				var wave := sin(_pulse_time * 16.0 + float(i) * 0.95) * 4.5 * sin(PI * frac)
				pts.append(base + perp * wave)
			_tether_line.points = pts


func _tick_stick(delta: float) -> void:
	_stick_remaining -= delta
	if _stick_remaining <= 0.0:
		expired_without_blink.emit()
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if state != State.FLYING or body == null or not is_instance_valid(body):
		return
	if not body.is_in_group("enemies"):
		return
	if body.has_method("is_dead") and body.is_dead():
		return

	state = State.STUCK_ENEMY
	stuck_enemy = body
	_local_offset = (global_position - body.global_position).limit_length(18.0)
	_stick_remaining = _stick_duration

	if _mark_system != null:
		_mark_system.apply_mark(body, _stick_duration, "rift_dagger")
	DamageSystem.apply_hit(body, _damage, {"source": "rift_dagger", "hit_pos": global_position})
	GameEvents.emit_vfx("hit", global_position, {"kind": "rift"})
	GameEvents.emit_sfx("mark_apply")
	if _stick_burst != null:
		_stick_burst.restart()
		_stick_burst.emitting = true


func _enter_ground_stick() -> void:
	state = State.STUCK_GROUND
	_stick_remaining = _stick_duration
	if _stick_burst != null:
		_stick_burst.restart()
		_stick_burst.emitting = true


func get_blink_destination(behind_offset: float) -> Vector2:
	if stuck_enemy != null and is_instance_valid(stuck_enemy):
		var facing: Vector2 = stuck_enemy.facing_dir if "facing_dir" in stuck_enemy else _dir
		var behind_dir := -facing.normalized()
		return stuck_enemy.global_position + behind_dir * behind_offset
	return global_position


func _draw() -> void:
	var ratio := 1.0 if state == State.FLYING else clampf(_stick_remaining / maxf(0.1, _stick_duration), 0.0, 1.0)
	var pulse := 1.0 + 0.14 * sin(_pulse_time * 10.0)

	# Countdown & rotating rune ring when anchored
	if state != State.FLYING:
		var r_spin := _pulse_time * 2.2
		draw_arc(Vector2.ZERO, 20.0 * pulse, -PI * 0.5, -PI * 0.5 + TAU * ratio, 24, Color("#22d3ee"), 2.4)
		for i in range(3):
			var a := r_spin + float(i) * (TAU / 3.0)
			draw_arc(Vector2.ZERO, 26.5, a, a + 0.72, 10, Color(0.66, 0.33, 0.97, 0.75), 1.6)

	# Glowing twin-edge Rift Dagger silhouette
	var poly := PackedVector2Array([
		Vector2(18.0, 0.0),
		Vector2(-5.5, -7.0),
		Vector2(-2.0, 0.0),
		Vector2(-5.5, 7.0),
	])
	draw_colored_polygon(poly, Color("#22d3ee"))
	draw_polyline(poly + PackedVector2Array([poly[0]]), Color.WHITE, 1.4)
	draw_line(Vector2(-2.0, 0.0), Vector2(14.0, 0.0), Color("#f8fafc"), 1.6)
