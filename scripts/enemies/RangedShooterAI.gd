class_name RangedShooterAI
extends Node

## Archer Sniper AI:
## - Holds ground steady at range; only repositions slowly when player gets too
##   close OR briefly between shots.
## - Replaces multi-bullet spread with a 2-phase Sniper Shot:
##     1. Track Phase (~0.95s): wider sniper lane tracks toward player.
##     2. Final Lock Phase (~0.42s): laser locks dead still with bright warning,
##        then fires 1 fast, wider-hitbox, high-damage Sniper bolt.

enum State { HOLD, REPOSITION, TELEGRAPH_TRACK, TELEGRAPH_LOCK, RECOVER }

const PROJECTILE_SCENE := preload("res://scenes/entities/Projectile.tscn")

var state: State = State.HOLD
var _enemy: EnemyBase = null
var _state_timer: float = 0.0
var _track_total: float = 0.84
var _cd_timer: float = 0.85
var _reposition_timer: float = 0.0
var _strafe_sign: float = 1.0
var _aim_dir: Vector2 = Vector2.LEFT


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy
	state = State.HOLD
	_cd_timer = randf_range(0.65, 1.3)
	_strafe_sign = 1.0 if randf() > 0.5 else -1.0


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

	match state:
		State.HOLD:
			_enemy.telegraph_data.clear()
			_enemy.turn_toward(to_player, delta, 0.85)
			_enemy.velocity = _enemy.knockback_vel
			if dist < bal.ranged_shooter_reposition_min_range:
				state = State.REPOSITION
				_reposition_timer = 0.70
			elif _cd_timer <= 0.0 and not _enemy.needs_turn_to_face(to_player, 58.0):
				_begin_sniper_track(to_player, bal)

		State.REPOSITION:
			_enemy.telegraph_data.clear()
			_enemy.turn_toward(to_player, delta, 0.85)
			var move_dir := Vector2.ZERO
			if dist < bal.ranged_shooter_reposition_min_range:
				move_dir = -to_player * 0.92 + to_player.orthogonal() * _strafe_sign * 0.35
			elif dist > bal.ranged_shooter_preferred_range + 85.0:
				move_dir = to_player
			else:
				move_dir = to_player.orthogonal() * _strafe_sign * 0.75
			_enemy.velocity = move_dir.normalized() * _enemy.move_speed + _enemy.knockback_vel
			_reposition_timer -= delta
			if dist >= bal.ranged_shooter_reposition_min_range and _reposition_timer <= 0.0:
				state = State.HOLD
				if _cd_timer <= 0.0:
					_begin_sniper_track(to_player, bal)

		State.TELEGRAPH_TRACK:
			# Tracks slowly before locking so moving off-line stays tactical
			_enemy.turn_toward(to_player, delta, 0.45)
			_aim_dir = _enemy.facing_dir
			_enemy.velocity = _enemy.knockback_vel * 0.25
			_state_timer -= delta
			var t_frac := 1.0 - clampf(_state_timer / maxf(0.01, _track_total), 0.0, 1.0)
			_enemy.telegraph_data = {
				"type": "line",
				"dir": _aim_dir,
				"length": 920.0,
				"width": 22.0,
				"progress": t_frac * 0.68,
				"locked": false,
			}
			if _state_timer <= 0.0:
				state = State.TELEGRAPH_LOCK
				_state_timer = bal.sniper_lock_duration * _enemy.cadence_scale
				GameEvents.emit_sfx("skill_ready", 0.03)

		State.TELEGRAPH_LOCK:
			# Dead-still lock-on window: punishes standing still, rewards late dodge
			_enemy.velocity = _enemy.knockback_vel * 0.15
			_state_timer -= delta
			var lock_total := maxf(0.01, bal.sniper_lock_duration * _enemy.cadence_scale)
			var l_frac := 1.0 - clampf(_state_timer / lock_total, 0.0, 1.0)
			_enemy.telegraph_data = {
				"type": "line",
				"dir": _aim_dir,
				"length": 920.0,
				"width": 22.0,
				"progress": 0.68 + 0.32 * l_frac,
				"locked": true,
			}
			if _state_timer <= 0.0:
				_fire_sniper_shot()
				state = State.RECOVER
				_state_timer = bal.ranged_shooter_recover_duration * _enemy.cadence_scale
				_cd_timer = bal.ranged_shooter_attack_cooldown * _enemy.cadence_scale
				_enemy.telegraph_data.clear()

		State.RECOVER:
			_enemy.turn_toward(to_player, delta, 0.3)
			_enemy.velocity = _enemy.knockback_vel
			_state_timer -= delta
			if _state_timer <= 0.0:
				_strafe_sign = -_strafe_sign if randf() < 0.45 else _strafe_sign
				if dist < bal.ranged_shooter_reposition_min_range + 45.0 or dist > bal.ranged_shooter_preferred_range + 90.0:
					state = State.REPOSITION
					_reposition_timer = 0.65
				else:
					state = State.HOLD

	if _enemy.is_inside_tree():
		_enemy.move_and_slide()
	MovementSystem.clamp_body_to_arena(_enemy, 22.0)


func _begin_sniper_track(to_player: Vector2, bal: BalanceConfig) -> void:
	state = State.TELEGRAPH_TRACK
	_track_total = _enemy.compute_attack_windup_duration(bal.sniper_track_duration, to_player)
	_state_timer = _track_total
	_aim_dir = _enemy.facing_dir
	GameEvents.emit_sfx("enemy_telegraph_ranged", 0.06)


func _fire_sniper_shot() -> void:
	if _enemy.projectile_parent == null or _enemy.balance == null:
		return
	var bal := _enemy.balance
	var dmg_scale := 1.0 + float(maxi(0, _enemy.area_index - 1)) * bal.enemy_area_damage_scale
	var proj: Projectile = PROJECTILE_SCENE.instantiate()
	proj.global_position = _enemy.global_position + _aim_dir * 22.0
	_enemy.projectile_parent.add_child(proj)
	proj.configure({
		"direction": _aim_dir,
		"speed": bal.sniper_bolt_speed,
		"max_range": 960.0,
		"is_player": false,
		"kind": "enemy_sniper",
		"damage": bal.sniper_damage * dmg_scale,
		"color": Color("#f472b6"),
		"trail_color": Color("#e879f9"),
	})
	GameEvents.emit_sfx("enemy_attack")
