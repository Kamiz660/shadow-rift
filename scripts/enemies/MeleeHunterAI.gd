class_name MeleeHunterAI
extends Node

## Pure behavior state machine for MeleeHunter ("Stalker").
## Faster chase speed + quick gap-close micro-dash when chasing mid-far targets,
## followed by telegraphed lunge & recovery window for Backstabs.

enum State { MOVE, GAP_DASH, TELEGRAPH, ATTACK, RECOVER }

var state: State = State.MOVE
var _enemy: EnemyBase = null
var _state_timer: float = 0.0
var _telegraph_total: float = 0.88
var _cd_timer: float = 0.6
var _gap_dash_cd: float = 1.4
var _lunge_dir: Vector2 = Vector2.LEFT
var _did_hit_player: bool = false


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy
	state = State.MOVE
	_cd_timer = randf_range(0.4, 1.0)
	_gap_dash_cd = randf_range(1.0, 2.2)


func tick_ai(delta: float) -> void:
	if _enemy == null or _enemy.balance == null:
		return
	var bal := _enemy.balance
	var player := _enemy.player
	if player == null or not is_instance_valid(player) or (player.has_method("is_dead") and player.is_dead()):
		_enemy.velocity = _enemy.knockback_vel
		if _enemy.is_inside_tree():
			_enemy.move_and_slide()
		MovementSystem.clamp_body_to_arena(_enemy, 22.0)
		return

	var to_player := VectorUtils.safe_direction(_enemy.global_position, player.global_position, _enemy.facing_dir)
	var dist := _enemy.global_position.distance_to(player.global_position)
	_cd_timer = maxf(0.0, _cd_timer - delta)
	_gap_dash_cd = maxf(0.0, _gap_dash_cd - delta)

	match state:
		State.MOVE:
			_enemy.telegraph_data.clear()
			_enemy.turn_toward(to_player, delta, 1.0)
			_enemy.velocity = to_player * _enemy.move_speed + _enemy.knockback_vel
			var can_face := not _enemy.needs_turn_to_face(to_player, 58.0)
			if dist <= bal.melee_hunter_lunge_range and _cd_timer <= 0.0 and can_face:
				state = State.TELEGRAPH
				_telegraph_total = _enemy.compute_attack_windup_duration(bal.melee_hunter_telegraph_duration, to_player)
				_state_timer = _telegraph_total
				_lunge_dir = _enemy.facing_dir
				GameEvents.emit_sfx("enemy_telegraph_melee", 0.08)
			elif dist > bal.melee_hunter_lunge_range * 1.15 and _gap_dash_cd <= 0.0 and can_face:
				state = State.GAP_DASH
				_state_timer = 0.16
				_gap_dash_cd = bal.melee_hunter_gap_dash_cooldown * _enemy.cadence_scale
				_lunge_dir = _enemy.facing_dir
				GameEvents.emit_vfx("hit", _enemy.global_position, {"kind": "enemy_hit"})

		State.GAP_DASH:
			_enemy.telegraph_data.clear()
			_enemy.velocity = _lunge_dir * bal.melee_hunter_gap_dash_speed + _enemy.knockback_vel * 0.25
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.MOVE

		State.TELEGRAPH:
			_enemy.turn_toward(to_player, delta, 0.10)
			_lunge_dir = _enemy.facing_dir
			_enemy.velocity = _enemy.knockback_vel * 0.3
			_state_timer -= delta
			var progress := 1.0 - clampf(_state_timer / maxf(0.01, _telegraph_total), 0.0, 1.0)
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
				_state_timer = bal.melee_hunter_recover_duration * _enemy.cadence_scale
				_cd_timer = bal.melee_hunter_attack_cooldown * _enemy.cadence_scale

		State.RECOVER:
			_enemy.turn_toward(to_player, delta, 0.3)
			_enemy.velocity = _enemy.knockback_vel
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.MOVE

	if _enemy.is_inside_tree():
		_enemy.move_and_slide()
	MovementSystem.clamp_body_to_arena(_enemy, 22.0)
