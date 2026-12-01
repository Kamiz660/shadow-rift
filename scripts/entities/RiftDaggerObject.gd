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
	queue_redraw()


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


func _enter_ground_stick() -> void:
	state = State.STUCK_GROUND
	_stick_remaining = _stick_duration


func get_blink_destination(behind_offset: float) -> Vector2:
	if stuck_enemy != null and is_instance_valid(stuck_enemy):
		var facing: Vector2 = stuck_enemy.facing_dir if "facing_dir" in stuck_enemy else _dir
		var behind_dir := -facing.normalized()
		return stuck_enemy.global_position + behind_dir * behind_offset
	return global_position


func _draw() -> void:
	var ratio := 1.0 if state == State.FLYING else clampf(_stick_remaining / maxf(0.1, _stick_duration), 0.0, 1.0)
	var pulse := 1.0 + 0.14 * sin(_pulse_time * 10.0)

	# Tether hint toward player when stuck
	if state != State.FLYING and _player != null and is_instance_valid(_player):
		var local_p := to_local(_player.global_position)
		draw_line(Vector2.ZERO, local_p, Color(0.13, 0.83, 0.93, 0.22), 1.5)

	# Countdown ring
	if state != State.FLYING:
		draw_arc(Vector2.ZERO, 20.0 * pulse, -PI * 0.5, -PI * 0.5 + TAU * ratio, 24, Color("#22d3ee"), 2.2)

	# Glowing Rift Dagger silhouette
	var poly := PackedVector2Array([
		Vector2(17.0, 0.0),
		Vector2(-6.0, -6.5),
		Vector2(-2.0, 0.0),
		Vector2(-6.0, 6.5),
	])
	draw_colored_polygon(poly, Color("#22d3ee"))
	draw_polyline(poly + PackedVector2Array([poly[0]]), Color.WHITE, 1.4)
