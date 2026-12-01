class_name MeleeHunterAI
extends Node

## Pure behavior state machine for MeleeHunter (no rendering code).
## Loop: MOVE -> TELEGRAPH (red dash lane) -> ATTACK (lunge) -> RECOVER (backstab window).

enum State { MOVE, TELEGRAPH, ATTACK, RECOVER }

var state: State = State.MOVE
var _enemy: EnemyBase = null
var _state_timer: float = 0.0
var _cd_timer: float = 0.6
var _lunge_dir: Vector2 = Vector2.LEFT
var _did_hit_player: bool = false


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy
	state = State.MOVE
	_cd_timer = randf_range(0.4, 1.0)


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
			_enemy.velocity = to_player * _enemy.move_speed + _enemy.knockback_vel
			if dist <= bal.melee_hunter_lunge_range and _cd_timer <= 0.0:
				state = State.TELEGRAPH
				_state_timer = bal.melee_hunter_telegraph_duration
				_lunge_dir = to_player
				_enemy.facing_dir = _lunge_dir
				GameEvents.emit_sfx("enemy_telegraph_melee", 0.08)

		State.TELEGRAPH:
			# Very slow turn during wind-up rewards dodging behind for Backstab
			_enemy.turn_toward(to_player, delta, 0.10)
			_lunge_dir = _enemy.facing_dir
			_enemy.velocity = _enemy.knockback_vel * 0.3
			_state_timer -= delta
			var progress := 1.0 - clampf(_state_timer / maxf(0.01, bal.melee_hunter_telegraph_duration), 0.0, 1.0)
			_enemy.telegraph_data = {
				"type": "line",
				"dir": _lunge_dir,
				"length": bal.melee_hunter_lunge_speed * bal.melee_hunter_lunge_duration,
				"width": 56.0,
				"progress": progress,
			}
			if _state_timer <= 0.0:
				state = State.ATTACK
				_state_timer = bal.melee_hunter_lunge_duration
				_did_hit_player = false
				_enemy.telegraph_data.clear()
				GameEvents.emit_sfx("enemy_attack")

		State.ATTACK:
			_enemy.velocity = _lunge_dir * bal.melee_hunter_lunge_speed
			if not _did_hit_player:
				var hit_dist := _enemy.global_position.distance_to(player.global_position)
				if hit_dist <= 40.0:
					_did_hit_player = true
					DamageSystem.apply_hit(player, _enemy.attack_damage, {"source": "melee_hunter", "hit_pos": player.global_position})
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.RECOVER
				_state_timer = bal.melee_hunter_recover_duration
				_cd_timer = bal.melee_hunter_attack_cooldown

		State.RECOVER:
			_enemy.turn_toward(to_player, delta, 0.3)
			_enemy.velocity = _enemy.knockback_vel
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.MOVE

	_enemy.move_and_slide()
	MovementSystem.clamp_body_to_arena(_enemy, 22.0)
