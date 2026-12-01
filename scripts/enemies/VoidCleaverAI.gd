class_name VoidCleaverAI
extends Node

## Heavy melee Cleaver ("VoidCleaver").
## Measured grounded walk speed with a dedicated Jump-Cleave attack:
## telegraphs a forward leap + wide arc cleave landing zone, hops forward sharply,
## slams the cone cleave, and exposes a generous Backstab recovery window.

enum State { MOVE, TELEGRAPH, JUMP_CLEAVE, RECOVER }

const JUMP_DURATION := 0.20

var state: State = State.MOVE
var _enemy: EnemyBase = null
var _state_timer: float = 0.0
var _cd_timer: float = 0.8
var _cleave_dir: Vector2 = Vector2.LEFT
var _jump_offset_len: float = 62.0


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy
	state = State.MOVE
	_cd_timer = randf_range(0.5, 1.1)


func tick_ai(delta: float) -> void:
	if _enemy == null or _enemy.balance == null:
		return
	var bal := _enemy.balance
	var player := _enemy.player
	if player == null or not is_instance_valid(player) or (player.has_method("is_dead") and player.is_dead()):
		_enemy.velocity = _enemy.knockback_vel
		_enemy.move_and_slide()
		MovementSystem.clamp_body_to_arena(_enemy, 24.0)
		return

	var to_player := VectorUtils.safe_direction(_enemy.global_position, player.global_position, _enemy.facing_dir)
	var dist := _enemy.global_position.distance_to(player.global_position)
	_cd_timer = maxf(0.0, _cd_timer - delta)
	_jump_offset_len = bal.void_cleaver_jump_speed * JUMP_DURATION

	match state:
		State.MOVE:
			_enemy.telegraph_data.clear()
			_enemy.turn_toward(to_player, delta, 1.0)
			_enemy.velocity = to_player * _enemy.move_speed + _enemy.knockback_vel
			if dist <= bal.void_cleaver_cleave_radius * 1.28 and _cd_timer <= 0.0:
				state = State.TELEGRAPH
				_state_timer = bal.void_cleaver_telegraph_duration
				_cleave_dir = _enemy.facing_dir
				GameEvents.emit_sfx("enemy_telegraph_melee", 0.06)

		State.TELEGRAPH:
			_enemy.turn_toward(to_player, delta, 0.08)
			_cleave_dir = _enemy.facing_dir
			_enemy.velocity = _enemy.knockback_vel * 0.2
			_state_timer -= delta
			var progress := 1.0 - clampf(_state_timer / maxf(0.01, bal.void_cleaver_telegraph_duration), 0.0, 1.0)
			_enemy.telegraph_data = {
				"type": "arc",
				"dir": _cleave_dir,
				"origin_offset": _cleave_dir * _jump_offset_len,
				"radius": bal.void_cleaver_cleave_radius,
				"angle_deg": bal.void_cleaver_cleave_angle_deg,
				"progress": progress,
			}
			if _state_timer <= 0.0:
				state = State.JUMP_CLEAVE
				_state_timer = JUMP_DURATION

		State.JUMP_CLEAVE:
			_enemy.velocity = _cleave_dir * bal.void_cleaver_jump_speed
			_state_timer -= delta
			var j_frac := clampf(1.0 - (_state_timer / JUMP_DURATION), 0.0, 1.0)
			var rem_dist := maxf(0.0, (1.0 - j_frac) * _jump_offset_len)
			_enemy.telegraph_data = {
				"type": "arc",
				"dir": _cleave_dir,
				"origin_offset": _cleave_dir * rem_dist,
				"radius": bal.void_cleaver_cleave_radius,
				"angle_deg": bal.void_cleaver_cleave_angle_deg,
				"progress": 1.0,
				"jump_height": sin(j_frac * PI),
			}
			if _state_timer <= 0.0:
				_execute_cleave()
				state = State.RECOVER
				_state_timer = bal.void_cleaver_recover_duration
				_cd_timer = bal.void_cleaver_attack_cooldown
				_enemy.telegraph_data.clear()

		State.RECOVER:
			_enemy.turn_toward(to_player, delta, 0.18)
			_enemy.velocity = _enemy.knockback_vel * 0.4
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.MOVE

	_enemy.move_and_slide()
	MovementSystem.clamp_body_to_arena(_enemy, 24.0)


func _execute_cleave() -> void:
	var bal := _enemy.balance
	var player := _enemy.player
	if player != null and is_instance_valid(player):
		if CollisionSystem.is_target_in_cone(
			_enemy.global_position,
			_cleave_dir,
			bal.void_cleaver_cleave_radius,
			bal.void_cleaver_cleave_angle_deg,
			player.global_position,
			bal.player_hurtbox_radius
		):
			DamageSystem.apply_hit(player, _enemy.attack_damage, {
				"source": "void_cleaver",
				"hit_pos": player.global_position,
			})
	GameEvents.emit_vfx("hit", _enemy.global_position + _cleave_dir * 68.0, {"kind": "enemy_hit"})
	GameEvents.emit_sfx("enemy_attack")
	GameEvents.emit_shake(4.8, 0.15)
