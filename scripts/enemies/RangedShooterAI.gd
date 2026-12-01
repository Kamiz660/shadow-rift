class_name RangedShooterAI
extends Node

## Pure behavior state machine for RangedShooter (no rendering code).
## Loop: MOVE (keep distance) -> TELEGRAPH (red aim line) -> ATTACK (projectile) -> RECOVER.

enum State { MOVE, TELEGRAPH, RECOVER }

const PROJECTILE_SCENE := preload("res://scenes/entities/Projectile.tscn")

var state: State = State.MOVE
var _enemy: EnemyBase = null
var _state_timer: float = 0.0
var _cd_timer: float = 0.9
var _strafe_sign: float = 1.0
var _aim_dir: Vector2 = Vector2.LEFT


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy
	state = State.MOVE
	_cd_timer = randf_range(0.7, 1.4)
	_strafe_sign = 1.0 if randf() > 0.5 else -1.0


func tick_ai(delta: float) -> void:
	if _enemy == null or _enemy.balance == null:
		return
	var bal := _enemy.balance
	var player := _enemy.player
	if player == null or not is_instance_valid(player) or (player.has_method("is_dead") and player.is_dead()):
		_enemy.velocity = _enemy.knockback_vel
		_enemy.move_and_slide()
		MovementSystem.clamp_body_to_arena(_enemy, 22.0)
		return

	var to_player := VectorUtils.safe_direction(_enemy.global_position, player.global_position, _enemy.facing_dir)
	var dist := _enemy.global_position.distance_to(player.global_position)
	_cd_timer = maxf(0.0, _cd_timer - delta)

	match state:
		State.MOVE:
			_enemy.telegraph_data.clear()
			_enemy.turn_toward(to_player, delta, 1.0)
			var move_dir := Vector2.ZERO
			if dist < bal.ranged_shooter_preferred_range - 75.0:
				move_dir = -to_player * 0.9 + to_player.orthogonal() * _strafe_sign * 0.45
			elif dist > bal.ranged_shooter_preferred_range + 85.0:
				move_dir = to_player
			else:
				move_dir = to_player.orthogonal() * _strafe_sign * 0.75
			_enemy.velocity = move_dir.normalized() * _enemy.move_speed + _enemy.knockback_vel

			if _cd_timer <= 0.0:
				state = State.TELEGRAPH
				_state_timer = bal.ranged_shooter_telegraph_duration
				_aim_dir = to_player
				GameEvents.emit_sfx("enemy_telegraph_ranged", 0.06)

		State.TELEGRAPH:
			_enemy.turn_toward(to_player, delta, 0.18)
			_aim_dir = _enemy.facing_dir
			_enemy.velocity = _enemy.knockback_vel * 0.3
			_state_timer -= delta
			var progress := 1.0 - clampf(_state_timer / maxf(0.01, bal.ranged_shooter_telegraph_duration), 0.0, 1.0)
			_enemy.telegraph_data = {
				"type": "line",
				"dir": _aim_dir,
				"length": 620.0,
				"width": 14.0,
				"progress": progress,
			}
			if _state_timer <= 0.0:
				_fire_shot()
				state = State.RECOVER
				_state_timer = bal.ranged_shooter_recover_duration
				_cd_timer = bal.ranged_shooter_attack_cooldown
				_enemy.telegraph_data.clear()

		State.RECOVER:
			_enemy.turn_toward(to_player, delta, 0.35)
			_enemy.velocity = _enemy.knockback_vel
			_state_timer -= delta
			if _state_timer <= 0.0:
				_strafe_sign = -_strafe_sign if randf() < 0.4 else _strafe_sign
				state = State.MOVE

	_enemy.move_and_slide()
	MovementSystem.clamp_body_to_arena(_enemy, 22.0)


func _fire_shot() -> void:
	if _enemy.projectile_parent == null or _enemy.balance == null:
		return
	var bal := _enemy.balance
	var angles: Array[float] = [0.0]
	if _enemy.area_index >= 3:
		angles = [-0.18, 0.0, 0.18]
	for offset_rad in angles:
		var shot_dir := _aim_dir.rotated(offset_rad)
		var proj: Projectile = PROJECTILE_SCENE.instantiate()
		proj.global_position = _enemy.global_position + shot_dir * 20.0
		_enemy.projectile_parent.add_child(proj)
		proj.configure({
			"direction": shot_dir,
			"speed": bal.ranged_shooter_projectile_speed,
			"max_range": 780.0,
			"is_player": false,
			"damage": _enemy.attack_damage,
			"color": Color("#fb7185"),
			"trail_color": Color("#f43f5e"),
		})
	GameEvents.emit_sfx("enemy_attack")
