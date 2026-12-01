class_name HeavyGuardianAI
extends Node

## Pure behavior state machine for HeavyGuardian & Area 5 Final Guardian (no rendering).
## Slow turn rate creates clear Backstab windows during telegraph & recovery.

enum State { MOVE, TELEGRAPH, RECOVER }

const PROJECTILE_SCENE := preload("res://scenes/entities/Projectile.tscn")

var state: State = State.MOVE
var _enemy: EnemyBase = null
var _state_timer: float = 0.0
var _cd_timer: float = 1.1


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy
	state = State.MOVE
	_cd_timer = randf_range(0.8, 1.5)


func tick_ai(delta: float) -> void:
	if _enemy == null or _enemy.balance == null:
		return
	var bal := _enemy.balance
	var player := _enemy.player
	if player == null or not is_instance_valid(player) or (player.has_method("is_dead") and player.is_dead()):
		_enemy.velocity = _enemy.knockback_vel
		_enemy.move_and_slide()
		MovementSystem.clamp_body_to_arena(_enemy, 28.0)
		return

	var to_player := VectorUtils.safe_direction(_enemy.global_position, player.global_position, _enemy.facing_dir)
	var dist := _enemy.global_position.distance_to(player.global_position)
	var slam_r := bal.final_boss_slam_radius if _enemy.is_boss else bal.heavy_guardian_slam_radius
	_cd_timer = maxf(0.0, _cd_timer - delta)

	match state:
		State.MOVE:
			_enemy.telegraph_data.clear()
			_enemy.turn_toward(to_player, delta, 1.0)
			_enemy.velocity = to_player * _enemy.move_speed + _enemy.knockback_vel
			if dist <= slam_r * 0.92 and _cd_timer <= 0.0:
				state = State.TELEGRAPH
				_state_timer = bal.heavy_guardian_telegraph_duration
				GameEvents.emit_sfx("enemy_telegraph", 0.05)

		State.TELEGRAPH:
			# Intentionally locks/crawls turn rate during heavy wind-up for Backstab windows
			_enemy.turn_toward(to_player, delta, 0.08)
			_enemy.velocity = _enemy.knockback_vel * 0.25
			_state_timer -= delta
			var progress := 1.0 - clampf(_state_timer / maxf(0.01, bal.heavy_guardian_telegraph_duration), 0.0, 1.0)
			_enemy.telegraph_data = {
				"type": "circle",
				"radius": slam_r,
				"progress": progress,
			}
			if _state_timer <= 0.0:
				_execute_slam(slam_r)
				state = State.RECOVER
				_state_timer = bal.heavy_guardian_recover_duration
				_cd_timer = bal.heavy_guardian_attack_cooldown * (0.8 if _enemy.is_boss else 1.0)
				_enemy.telegraph_data.clear()

		State.RECOVER:
			_enemy.turn_toward(to_player, delta, 0.25)
			_enemy.velocity = _enemy.knockback_vel * 0.5
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.MOVE

	_enemy.move_and_slide()
	MovementSystem.clamp_body_to_arena(_enemy, 28.0)


func _execute_slam(slam_r: float) -> void:
	var player := _enemy.player
	if player != null and is_instance_valid(player):
		if _enemy.global_position.distance_to(player.global_position) <= slam_r:
			DamageSystem.apply_hit(player, _enemy.attack_damage, {"source": "heavy_slam", "hit_pos": player.global_position})
	GameEvents.emit_vfx("hit", _enemy.global_position, {"kind": "enemy_hit"})
	GameEvents.emit_sfx("enemy_attack")
	GameEvents.emit_shake(6.5 if _enemy.is_boss else 4.0, 0.16)

	if _enemy.is_boss and _enemy.projectile_parent != null and _enemy.balance != null:
		var count := 8
		for i in range(count):
			var dir := Vector2.RIGHT.rotated(float(i) * (TAU / float(count)))
			var proj: Projectile = PROJECTILE_SCENE.instantiate()
			proj.global_position = _enemy.global_position + dir * 24.0
			_enemy.projectile_parent.add_child(proj)
			proj.configure({
				"direction": dir,
				"speed": _enemy.balance.ranged_shooter_projectile_speed * 0.85,
				"max_range": 700.0,
				"is_player": false,
				"damage": _enemy.attack_damage * 0.7,
				"color": Color("#fbbf24"),
				"trail_color": Color("#f43f5e"),
			})
