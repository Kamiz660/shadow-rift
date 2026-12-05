class_name VoidCleaverAI
extends Node

## Heavy melee Cleaver ("VoidCleaver").
## Decoupled Gap-Jump and Cleave Attack:
## - GAP_JUMP triggers only when the player is far away; hops cleanly with zero
##   floor telegraph lines and immediately enters Cleave windup upon landing.
## - TELEGRAPH -> CLEAVE_STRIKE handles the close-range scythe arc cleanly.

enum State { MOVE, GAP_JUMP, POST_JUMP_SETTLE, TELEGRAPH, CLEAVE_STRIKE, RECOVER }

const JUMP_DURATION := 0.28
const SETTLE_DURATION := 0.10
const STRIKE_DURATION := 0.10

var state: State = State.MOVE
var _enemy: EnemyBase = null
var _state_timer: float = 0.0
var _telegraph_total: float = 1.05
var _cd_timer: float = 0.8
var _jump_cd: float = 1.2
var _jump_dir: Vector2 = Vector2.LEFT
var _cleave_dir: Vector2 = Vector2.LEFT


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy
	state = State.MOVE
	_cd_timer = randf_range(0.45, 0.95)
	_jump_cd = randf_range(0.8, 1.6)


func tick_ai(delta: float) -> void:
	if _enemy == null or _enemy.balance == null:
		return
	var bal := _enemy.balance
	var player := _enemy.player
	if player == null or not is_instance_valid(player) or (player.has_method("is_dead") and player.is_dead()):
		_enemy.visual_jump_height = 0.0
		_enemy.telegraph_data.clear()
		_enemy.velocity = _enemy.knockback_vel
		if _enemy.is_inside_tree():
			_enemy.move_and_slide()
		MovementSystem.clamp_body_to_arena(_enemy, 24.0)
		return

	var to_player := VectorUtils.safe_direction(_enemy.global_position, player.global_position, _enemy.facing_dir)
	var dist := _enemy.global_position.distance_to(player.global_position)
	_cd_timer = maxf(0.0, _cd_timer - delta)
	_jump_cd = maxf(0.0, _jump_cd - delta)

	match state:
		State.MOVE:
			_enemy.telegraph_data.clear()
			_enemy.visual_jump_height = 0.0
			_enemy.turn_toward(to_player, delta, 1.0)
			_enemy.velocity = to_player * _enemy.move_speed + _enemy.knockback_vel
			var can_face := not _enemy.needs_turn_to_face(to_player, 62.0)
			if dist <= bal.void_cleaver_cleave_radius * 1.02 and _cd_timer <= 0.0 and can_face:
				_begin_cleave_telegraph(to_player, bal)
			elif dist > bal.void_cleaver_cleave_radius * 1.25 and _jump_cd <= 0.0 and can_face:
				state = State.GAP_JUMP
				_state_timer = JUMP_DURATION
				_jump_cd = bal.void_cleaver_jump_cooldown * _enemy.cadence_scale
				_jump_dir = _enemy.facing_dir
				_enemy.telegraph_data.clear()

		State.GAP_JUMP:
			# Pure gap-close leap: zero telegraph lines, elevated silhouette only
			_enemy.telegraph_data.clear()
			_enemy.velocity = _jump_dir * bal.void_cleaver_jump_speed
			_state_timer -= delta
			var j_frac := clampf(1.0 - (_state_timer / JUMP_DURATION), 0.0, 1.0)
			_enemy.visual_jump_height = sin(j_frac * PI)
			if _state_timer <= 0.0 or dist <= bal.void_cleaver_cleave_radius * 0.65:
				_enemy.visual_jump_height = 0.0
				_enemy.velocity = Vector2.ZERO
				GameEvents.emit_vfx("hit", _enemy.global_position, {"kind": "enemy_hit"})
				state = State.POST_JUMP_SETTLE
				_state_timer = SETTLE_DURATION

		State.POST_JUMP_SETTLE:
			_enemy.telegraph_data.clear()
			_enemy.visual_jump_height = 0.0
			_enemy.turn_toward(to_player, delta, 2.5)
			_enemy.velocity = _enemy.knockback_vel * 0.2
			_state_timer -= delta
			if _state_timer <= 0.0:
				_begin_cleave_telegraph(to_player, bal)

		State.TELEGRAPH:
			_enemy.visual_jump_height = 0.0
			_enemy.turn_toward(to_player, delta, 0.10)
			_cleave_dir = _enemy.facing_dir
			_enemy.velocity = _enemy.knockback_vel * 0.2
			_state_timer -= delta
			var progress := 1.0 - clampf(_state_timer / maxf(0.01, _telegraph_total), 0.0, 1.0)
			_enemy.telegraph_data = {
				"type": "arc",
				"dir": _cleave_dir,
				"radius": bal.void_cleaver_cleave_radius,
				"angle_deg": bal.void_cleaver_cleave_angle_deg,
				"progress": progress,
			}
			if _state_timer <= 0.0:
				_execute_cleave()
				_enemy.telegraph_data.clear()
				state = State.CLEAVE_STRIKE
				_state_timer = STRIKE_DURATION

		State.CLEAVE_STRIKE:
			_enemy.velocity = _cleave_dir * 95.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.RECOVER
				_state_timer = bal.void_cleaver_recover_duration * _enemy.cadence_scale
				_cd_timer = bal.void_cleaver_attack_cooldown * _enemy.cadence_scale

		State.RECOVER:
			_enemy.visual_jump_height = 0.0
			_enemy.turn_toward(to_player, delta, 0.20)
			_enemy.velocity = _enemy.knockback_vel * 0.4
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.MOVE

	if _enemy.is_inside_tree():
		_enemy.move_and_slide()
	MovementSystem.clamp_body_to_arena(_enemy, 24.0)


func _begin_cleave_telegraph(to_player: Vector2, bal: BalanceConfig) -> void:
	state = State.TELEGRAPH
	_telegraph_total = _enemy.compute_attack_windup_duration(bal.void_cleaver_telegraph_duration, to_player)
	_state_timer = _telegraph_total
	_cleave_dir = _enemy.facing_dir
	_enemy.telegraph_data = {
		"type": "arc",
		"dir": _cleave_dir,
		"radius": bal.void_cleaver_cleave_radius,
		"angle_deg": bal.void_cleaver_cleave_angle_deg,
		"progress": 0.0,
	}
	GameEvents.emit_sfx("enemy_telegraph_melee", 0.06)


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
