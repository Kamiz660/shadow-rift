class_name RiftDaggerObject
extends Area2D

## Skill 1 (Q) Dropped Rift Blade:
## - Starts fast and smoothly decelerates with distance so mid-flight teleports stay accurate.
## - Lighter visual trail in flight, passes cleanly through enemies (light slice dmg).
## - Drops onto the arena floor with a clear AoE perimeter ring indicating its collection radius.
## - Collected via second [Q] press (teleport + inertia slide) OR walking over its AoE zone.

signal expired_without_blink()

enum State { FLYING, STUCK_GROUND }

var state: State = State.FLYING
var stuck_enemy: Node2D = null # Kept as null unless set by external script; Q now drops to floor

var _dir: Vector2 = Vector2.RIGHT
var _initial_speed: float = 1150.0
var _min_speed: float = 140.0
var _max_range: float = 440.0
var _stick_duration: float = 5.5
var _damage: float = 12.0
var _aoe_radius: float = 85.0
var _traveled: float = 0.0
var _stick_remaining: float = 0.0
var _pulse_time: float = 0.0
var _pickup_arm_delay: float = 0.22
var _hit_ids: Dictionary = {}

var _player: Node2D = null
var _flight_trail: Line2D = null
var _trail_pts: PackedVector2Array = PackedVector2Array()
var _glow_sprite: Sprite2D = null
var _drop_burst: GPUParticles2D = null


func launch(
	dir: Vector2,
	balance: BalanceConfig,
	player: Node2D,
	_mark_system: MarkSystem,
	damage: float,
	aoe_radius: float = 85.0
) -> void:
	_dir = dir.normalized()
	_initial_speed = balance.rift_dagger_speed
	_min_speed = balance.rift_dagger_min_speed
	_max_range = balance.rift_dagger_max_range
	_stick_duration = balance.rift_dagger_stick_duration
	_damage = damage
	_aoe_radius = aoe_radius
	_player = player
	rotation = _dir.angle()
	collision_layer = 1 << 3
	collision_mask = 1 << 2


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# Lighter, cleaner trail in flight so it never obscures combat
	_flight_trail = ProceduralTextures.create_tapered_trail(
		3.2,
		Color(0.22, 0.90, 0.98, 0.44),
		Color(0.22, 0.90, 0.98, 0.0),
		true
	)
	_flight_trail.top_level = true
	_flight_trail.z_index = -1
	add_child(_flight_trail)

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_sprite = Sprite2D.new()
	_glow_sprite.texture = ProceduralTextures.get_soft_disc_texture(64)
	_glow_sprite.material = add_mat
	_glow_sprite.scale = Vector2(0.58, 0.58)
	_glow_sprite.modulate = Color(0.15, 0.88, 0.98, 0.28)
	add_child(_glow_sprite)

	_drop_burst = ProceduralTextures.create_burst_particles({
		"amount": 12,
		"lifetime": 0.30,
		"min_speed": 35.0,
		"max_speed": 115.0,
		"color_start": Color(0.28, 0.94, 1.0, 0.85),
		"color_end": Color(0.22, 0.74, 0.97, 0.0),
		"min_scale": 0.22,
		"max_scale": 0.52,
	})
	add_child(_drop_burst)


func can_collect_on_foot(player_pos: Vector2) -> bool:
	if state != State.STUCK_GROUND or _pickup_arm_delay > 0.0:
		return false
	return player_pos.distance_to(global_position) <= _aoe_radius


func _physics_process(delta: float) -> void:
	_pulse_time += delta
	_pickup_arm_delay = maxf(0.0, _pickup_arm_delay - delta)
	match state:
		State.FLYING:
			var frac := clampf(_traveled / maxf(1.0, _max_range), 0.0, 1.0)
			# Decelerate cleanly over flight so player can time mid-air Q accurately
			var cur_speed := lerpf(_initial_speed, _min_speed, pow(frac, 0.68))
			var step := cur_speed * delta
			var next_pos := global_position + _dir * step
			_traveled += step
			if not GameConfig.ARENA_RECT.grow(-18.0).has_point(next_pos):
				global_position = VectorUtils.clamp_to_rect(next_pos, GameConfig.ARENA_RECT, 22.0)
				_enter_ground_drop()
			else:
				global_position = next_pos
				if _traveled >= _max_range:
					_enter_ground_drop()
		State.STUCK_GROUND:
			_tick_stick(delta)
	_update_flight_trail()
	queue_redraw()


func _update_flight_trail() -> void:
	if state == State.FLYING:
		var updated := PackedVector2Array([global_position])
		for i in range(mini(_trail_pts.size(), 5)):
			updated.append(_trail_pts[i])
		_trail_pts = updated
		if _flight_trail != null:
			_flight_trail.points = _trail_pts
			_flight_trail.visible = true
	else:
		if _flight_trail != null:
			_flight_trail.visible = false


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
	var bid := body.get_instance_id()
	if _hit_ids.has(bid):
		return
	_hit_ids[bid] = true

	# Light pass-through slice without snagging; blade continues forward to drop point
	DamageSystem.apply_hit(body, _damage, {"source": "rift_dagger", "hit_pos": global_position})
	GameEvents.emit_vfx("hit", global_position, {"kind": "rift"})
	GameEvents.emit_sfx("stab_hit", 0.08)


func _enter_ground_drop() -> void:
	state = State.STUCK_GROUND
	_stick_remaining = _stick_duration
	_pickup_arm_delay = 0.16
	# Settle cleanly at a crisp angled floor blade pose
	rotation = -0.58
	if _drop_burst != null:
		_drop_burst.restart()
		_drop_burst.emitting = true


func get_blink_destination(behind_offset: float) -> Vector2:
	if stuck_enemy != null and is_instance_valid(stuck_enemy):
		var facing: Vector2 = stuck_enemy.facing_dir if "facing_dir" in stuck_enemy else _dir
		return stuck_enemy.global_position - facing.normalized() * behind_offset
	return global_position


func get_throw_direction() -> Vector2:
	return _dir


func _draw() -> void:
	var ratio := 1.0 if state == State.FLYING else clampf(_stick_remaining / maxf(0.1, _stick_duration), 0.0, 1.0)
	var pulse := 1.0 + 0.04 * sin(_pulse_time * 7.5)

	# Clear AoE collection & slash radius indicator when dropped on floor (drawn unrotated in world space via inverse rot)
	if state == State.STUCK_GROUND:
		draw_set_transform(Vector2.ZERO, -rotation, Vector2.ONE)
		draw_circle(Vector2.ZERO, _aoe_radius, Color(0.13, 0.85, 0.98, 0.055))
		draw_arc(Vector2.ZERO, _aoe_radius * pulse, 0.0, TAU, 36, Color(0.18, 0.90, 1.0, 0.62), 1.8)
		# Crisp timer arc directly around the dropped blade
		draw_arc(Vector2.ZERO, 22.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 24, Color("#22d3ee"), 2.2)
		draw_circle(Vector2(-2.0, 10.0), 10.0, Color(0.02, 0.04, 0.08, 0.45))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Distinct dropped spectral katana/shortblade look (wide steel/cyan fuller + crossguard + pommel)
	var blade := PackedVector2Array([
		Vector2(21.0, -1.5),
		Vector2(13.0, -5.5),
		Vector2(-10.0, -4.5),
		Vector2(-10.0, 4.5),
		Vector2(14.0, 3.5),
	])
	draw_colored_polygon(blade, Color("#0f283b") if state == State.STUCK_GROUND else Color("#164e63"))
	draw_polyline(blade + PackedVector2Array([blade[0]]), Color("#22d3ee"), 1.8)
	draw_line(Vector2(-8.0, -0.5), Vector2(18.0, -0.8), Color("#f8fafc"), 2.2)
	# Crossguard & hilt pommel
	draw_rect(Rect2(Vector2(-13.0, -8.0), Vector2(3.5, 16.0)), Color("#38bdf8"))
	draw_rect(Rect2(Vector2(-21.0, -2.2), Vector2(8.0, 4.4)), Color("#1e293b"))
	draw_circle(Vector2(-21.0, 0.0), 2.8, Color("#22d3ee"))
