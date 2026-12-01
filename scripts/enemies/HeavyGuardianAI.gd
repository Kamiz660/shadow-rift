class_name HeavyGuardianAI
extends Node

## Pure behavior state machine for Juggernaut (HeavyGuardian) AND Area 5 Boss
## ("Malakor, The Severed Regent").
## Juggernaut: wide slam circle + slow turning + long punish recovery.
## Malakor Boss: 4 distinct Soulslike telegraphed patterns (Shatter Slam,
## Regent's Verdict wide cleave, Void Charge corridor, and bounded Summon Vassals)
## with Phase 2 escalation below 50% HP.

enum State { MOVE, TELEGRAPH, CHARGE_ATTACK, RECOVER }
enum BossPattern { SLAM, CLEAVE, CHARGE, SUMMON }

const PROJECTILE_SCENE := preload("res://scenes/entities/Projectile.tscn")

var state: State = State.MOVE
var _enemy: EnemyBase = null
var _state_timer: float = 0.0
var _cd_timer: float = 1.1
var _telegraph_total: float = 1.4

var _active_pattern: BossPattern = BossPattern.SLAM
var _boss_cycle_idx: int = 0
var _summon_timer: float = 13.5
var _attack_dir: Vector2 = Vector2.LEFT
var _did_charge_hit: bool = false


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy
	state = State.MOVE
	_cd_timer = 0.95 if enemy.is_boss else randf_range(0.8, 1.4)
	_boss_cycle_idx = 0
	_summon_timer = 13.5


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
	_cd_timer = maxf(0.0, _cd_timer - delta)
	if _enemy.is_boss and _summon_timer > 0.0:
		_summon_timer = maxf(0.0, _summon_timer - delta)

	var slam_r := bal.final_boss_slam_radius if _enemy.is_boss else bal.heavy_guardian_slam_radius

	match state:
		State.MOVE:
			_enemy.telegraph_data.clear()
			var p2 := _is_phase_2()
			_enemy.turn_toward(to_player, delta, 1.15 if p2 else 1.0)
			var spd := _enemy.move_speed * (1.18 if p2 else 1.0)
			_enemy.velocity = to_player * spd + _enemy.knockback_vel
			if _cd_timer <= 0.0:
				if _enemy.is_boss:
					_try_start_boss_pattern(dist, to_player)
				elif dist <= slam_r * 0.90:
					_start_telegraph(BossPattern.SLAM, bal.heavy_guardian_telegraph_duration, to_player)

		State.TELEGRAPH:
			var turn_mult := 0.05 if (_active_pattern == BossPattern.CLEAVE or _active_pattern == BossPattern.CHARGE) else 0.08
			_enemy.turn_toward(to_player, delta, turn_mult)
			if _active_pattern == BossPattern.CLEAVE or _active_pattern == BossPattern.CHARGE:
				_attack_dir = _enemy.facing_dir
			_enemy.velocity = _enemy.knockback_vel * 0.15
			_state_timer -= delta
			var progress := 1.0 - clampf(_state_timer / maxf(0.01, _telegraph_total), 0.0, 1.0)
			_update_telegraph_payload(slam_r, progress)
			if _state_timer <= 0.0:
				_resolve_telegraph_end(slam_r)

		State.CHARGE_ATTACK:
			var charge_spd := 560.0 if _is_phase_2() else 500.0
			_enemy.velocity = _attack_dir * charge_spd
			if not _did_charge_hit and _enemy.global_position.distance_to(player.global_position) <= 44.0:
				_did_charge_hit = true
				DamageSystem.apply_hit(player, _enemy.attack_damage * 1.1, {
					"source": "boss_charge",
					"hit_pos": player.global_position,
				})
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.RECOVER
				_state_timer = 1.25
				_cd_timer = 1.6

		State.RECOVER:
			_enemy.turn_toward(to_player, delta, 0.18)
			_enemy.velocity = _enemy.knockback_vel * 0.35
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.MOVE

	_enemy.move_and_slide()
	MovementSystem.clamp_body_to_arena(_enemy, 32.0 if _enemy.is_boss else 28.0)


func _is_phase_2() -> bool:
	return _enemy != null and _enemy.is_boss and _enemy.current_health <= _enemy.max_health * 0.50


func _try_start_boss_pattern(dist: float, to_player: Vector2) -> void:
	var p2 := _is_phase_2()
	var dur_scale := 0.86 if p2 else 1.0

	# Bounded anti-stall summon move if duel drags out & minion cap < 2
	var mgr := _enemy.get_parent()
	var minion_count: int = int(mgr.get_boss_summon_count()) if (mgr != null and mgr.has_method("get_boss_summon_count")) else 0
	if _summon_timer <= 0.0 and minion_count < 2 and _boss_cycle_idx >= 2:
		_start_telegraph(BossPattern.SUMMON, 1.45 * dur_scale, to_player)
		return

	# Cycle through distinct Soulslike moves adapted softly to distance
	var choice := _boss_cycle_idx % 3
	if dist > 250.0 and choice != 2:
		choice = 2 # Force Void Charge if player kiting very far away

	_boss_cycle_idx += 1
	match choice:
		0:
			_start_telegraph(BossPattern.CLEAVE, 1.28 * dur_scale, to_player)
		1:
			_start_telegraph(BossPattern.SLAM, 1.38 * dur_scale, to_player)
		_:
			_start_telegraph(BossPattern.CHARGE, 1.32 * dur_scale, to_player)


func _start_telegraph(pattern: BossPattern, duration: float, to_player: Vector2) -> void:
	_active_pattern = pattern
	_telegraph_total = maxf(0.25, duration)
	_state_timer = _telegraph_total
	_attack_dir = to_player
	_enemy.facing_dir = to_player
	state = State.TELEGRAPH
	if pattern == BossPattern.SUMMON:
		GameEvents.emit_sfx("malakor_summon", 0.04)
	else:
		GameEvents.emit_sfx("enemy_telegraph_heavy", 0.05)


func _update_telegraph_payload(slam_r: float, progress: float) -> void:
	match _active_pattern:
		BossPattern.SLAM:
			_enemy.telegraph_data = {
				"type": "circle",
				"radius": slam_r,
				"progress": progress,
			}
		BossPattern.CLEAVE:
			_enemy.telegraph_data = {
				"type": "arc",
				"dir": _attack_dir,
				"radius": 230.0,
				"angle_deg": 140.0,
				"progress": progress,
			}
		BossPattern.CHARGE:
			_enemy.telegraph_data = {
				"type": "line",
				"dir": _attack_dir,
				"length": 310.0,
				"width": 64.0,
				"progress": progress,
			}
		BossPattern.SUMMON:
			_enemy.telegraph_data = {
				"type": "summon",
				"radius": 92.0,
				"progress": progress,
			}


func _resolve_telegraph_end(slam_r: float) -> void:
	var bal := _enemy.balance
	_enemy.telegraph_data.clear()
	match _active_pattern:
		BossPattern.SLAM:
			_execute_slam(slam_r)
			state = State.RECOVER
			_state_timer = 1.25 if _enemy.is_boss else bal.heavy_guardian_recover_duration
			_cd_timer = (1.65 if _is_phase_2() else 2.1) if _enemy.is_boss else bal.heavy_guardian_attack_cooldown
		BossPattern.CLEAVE:
			_execute_cleave()
			state = State.RECOVER
			_state_timer = 1.25
			_cd_timer = 1.65 if _is_phase_2() else 2.0
		BossPattern.CHARGE:
			state = State.CHARGE_ATTACK
			_state_timer = 0.56
			_did_charge_hit = false
			GameEvents.emit_sfx("enemy_attack")
		BossPattern.SUMMON:
			_execute_summon()
			state = State.RECOVER
			_state_timer = 0.95
			_cd_timer = 2.0
			_summon_timer = 16.5


func _execute_slam(slam_r: float) -> void:
	var player := _enemy.player
	if player != null and is_instance_valid(player):
		if _enemy.global_position.distance_to(player.global_position) <= slam_r:
			DamageSystem.apply_hit(player, _enemy.attack_damage, {"source": "heavy_slam", "hit_pos": player.global_position})
	GameEvents.emit_vfx("hit", _enemy.global_position, {"kind": "enemy_hit"})
	GameEvents.emit_sfx("boss_slam" if _enemy.is_boss else "enemy_attack")
	GameEvents.emit_shake(7.5 if _enemy.is_boss else 4.5, 0.18)

	if _enemy.is_boss and _enemy.projectile_parent != null and _enemy.balance != null:
		var count := 8 if _is_phase_2() else 6
		for i in range(count):
			var dir := Vector2.RIGHT.rotated(float(i) * (TAU / float(count)))
			var proj: Projectile = PROJECTILE_SCENE.instantiate()
			proj.global_position = _enemy.global_position + dir * 26.0
			_enemy.projectile_parent.add_child(proj)
			proj.configure({
				"direction": dir,
				"speed": 205.0,
				"max_range": 700.0,
				"is_player": false,
				"damage": _enemy.attack_damage * 0.65,
				"color": Color("#fbbf24"),
				"trail_color": Color("#f59e0b"),
			})


func _execute_cleave() -> void:
	var player := _enemy.player
	var bal := _enemy.balance
	if player != null and is_instance_valid(player):
		if CollisionSystem.is_target_in_cone(
			_enemy.global_position,
			_attack_dir,
			230.0,
			140.0,
			player.global_position,
			bal.player_hurtbox_radius
		):
			DamageSystem.apply_hit(player, _enemy.attack_damage * 1.15, {
				"source": "boss_cleave",
				"hit_pos": player.global_position,
			})
	GameEvents.emit_vfx("hit", _enemy.global_position + _attack_dir * 92.0, {"kind": "enemy_hit"})
	GameEvents.emit_sfx("boss_slam", 0.06)
	GameEvents.emit_shake(6.5, 0.16)


func _execute_summon() -> void:
	var mgr := _enemy.get_parent()
	if mgr == null or not mgr.has_method("spawn_boss_minion"):
		return
	var p2 := _is_phase_2()
	if p2:
		mgr.spawn_boss_minion("void_cleaver", _enemy.global_position, _enemy.area_index)
		if mgr.get_boss_summon_count() < 2:
			mgr.spawn_boss_minion("melee_hunter", _enemy.global_position, _enemy.area_index)
	else:
		mgr.spawn_boss_minion("void_cleaver", _enemy.global_position, _enemy.area_index)
	GameEvents.emit_vfx("hit", _enemy.global_position, {"kind": "mark_pop"})
	GameEvents.emit_sfx("mark_apply", 0.04)
	GameEvents.emit_shake(5.0, 0.14)
