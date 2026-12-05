class_name HeavyGuardianAI
extends Node

## Pure behavior state machine for Siege Bastion (HeavyGuardian) AND Area 5 Boss
## ("Malakor, The Severed Regent").
## HeavyGuardian ("Siege Bastion"):
##   - Shielded Bull-Rush Charge + Frontal Seismic Fissure Cone + rare, slower (+0.5s) Siege Slam.
##   - Slow turn speed & realistic flanking delay (never snaps facing on telegraph start).
## Malakor Boss Variants (switchable in Pause/Dev Settings):
##   0: COMBINED_REGENT, 1: APEX_CHIMERA, 2: VOID_EXECUTIONER
##   Circles are +0.5s slower and appear rarely (~1 in 5-6 cycles).

enum State {
	MOVE,
	GAP_JUMP,
	TELEGRAPH,
	CHARGE_ATTACK,
	COMBO_DASH,
	TRIPLE_SNIPER_TRACK,
	TRIPLE_SNIPER_LOCK,
	RECOVER,
	WALL_STUN,
}

enum BossPattern {
	SLAM,
	CLEAVE,
	CHARGE,
	SUMMON,
	CLEAVE_DASH_CLEAVE,
	GAP_JUMP_SLAM,
	TRIPLE_SNIPER,
	VOID_RING,
	EXECUTION_CAGE,
	SEISMIC_CONE,
}

const PROJECTILE_SCENE := preload("res://scenes/entities/Projectile.tscn")
const BOSS_JUMP_DURATION := 0.34
const GUARDIAN_CHARGE_SPEED := 520.0
const GUARDIAN_CHARGE_DURATION := 0.72
const WALL_STUN_DURATION := 2.2
const VOID_RING_INNER := 118.0
const VOID_RING_OUTER := 410.0
const CAGE_BEAM_HALF_LEN := 520.0
const CAGE_BEAM_WIDTH := 34.0

var state: State = State.MOVE
var _enemy: EnemyBase = null
var _state_timer: float = 0.0
var _cd_timer: float = 1.0
var _telegraph_total: float = 1.3

var _active_pattern: BossPattern = BossPattern.SEISMIC_CONE
var _boss_cycle_idx: int = 0
var _guardian_cycle_idx: int = 0
var _summon_timer: float = 12.0
var _attack_dir: Vector2 = Vector2.LEFT
var _did_charge_hit: bool = false

# Combo, Triple Sniper, Jump, & Cage tracking
var _combo_step: int = 0
var _sniper_shots_left: int = 0
var _cage_center: Vector2 = Vector2.ZERO
var _cage_base_angle: float = 0.0
var _highest_milestone_triggered: int = 0
var _queued_milestone_attack: int = 0


func setup(enemy: EnemyBase) -> void:
	_enemy = enemy
	state = State.MOVE
	_cd_timer = 0.75 if enemy.is_boss else randf_range(0.7, 1.2)
	_boss_cycle_idx = 0
	_guardian_cycle_idx = 0
	_summon_timer = 11.5
	_combo_step = 0
	_sniper_shots_left = 0
	_highest_milestone_triggered = 0
	_queued_milestone_attack = 0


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
		MovementSystem.clamp_body_to_arena(_enemy, 28.0)
		return

	var to_player := VectorUtils.safe_direction(_enemy.global_position, player.global_position, _enemy.facing_dir)
	var dist := _enemy.global_position.distance_to(player.global_position)
	_cd_timer = maxf(0.0, _cd_timer - delta)
	if _enemy.is_boss:
		if _summon_timer > 0.0:
			_summon_timer = maxf(0.0, _summon_timer - delta)
		_check_hp_milestones()

	var slam_r := bal.final_boss_slam_radius if _enemy.is_boss else bal.heavy_guardian_slam_radius

	match state:
		State.MOVE:
			_enemy.telegraph_data.clear()
			_enemy.visual_jump_height = 0.0
			_enemy.is_stunned = false
			var tier := _get_boss_tier()
			var turn_mult := 1.0 + float(tier) * 0.14
			_enemy.turn_toward(to_player, delta, turn_mult)
			var base_boss_mult := 1.34 if _enemy.is_boss else 1.0
			var tier_mult := 1.0 + float(tier) * 0.12
			_enemy.velocity = to_player * (_enemy.move_speed * base_boss_mult * tier_mult) + _enemy.knockback_vel
			if _cd_timer <= 0.0:
				if _enemy.is_boss:
					_try_start_boss_pattern(dist, to_player)
				else:
					_try_start_guardian_pattern(dist, to_player, slam_r, bal)

		State.GAP_JUMP:
			_enemy.telegraph_data.clear()
			_enemy.velocity = _attack_dir * (480.0 + float(_get_boss_tier()) * 45.0)
			_state_timer -= delta
			var j_frac := clampf(1.0 - (_state_timer / BOSS_JUMP_DURATION), 0.0, 1.0)
			_enemy.visual_jump_height = sin(j_frac * PI) * 1.4
			if _state_timer <= 0.0 or dist <= 92.0:
				_enemy.visual_jump_height = 0.0
				_enemy.velocity = Vector2.ZERO
				GameEvents.emit_vfx("hit", _enemy.global_position, {"kind": "enemy_hit"})
				GameEvents.emit_shake(4.0, 0.12)
				# +0.5s slower landing Slam (0.96s total) so player can react fairly
				_start_telegraph(BossPattern.SLAM, 0.96 * _get_boss_dur_scale(true), to_player, true)

		State.TELEGRAPH:
			var is_dir_atk := _active_pattern in [
				BossPattern.CLEAVE, BossPattern.CLEAVE_DASH_CLEAVE, BossPattern.CHARGE, BossPattern.SEISMIC_CONE
			]
			var turn_mult := 0.02 if (_active_pattern == BossPattern.CHARGE and not _enemy.is_boss) else (0.06 if is_dir_atk else 0.10)
			_enemy.turn_toward(to_player, delta, turn_mult)
			if is_dir_atk:
				_attack_dir = _enemy.facing_dir
			_enemy.velocity = _enemy.knockback_vel * 0.12
			_state_timer -= delta
			var progress := 1.0 - clampf(_state_timer / maxf(0.01, _telegraph_total), 0.0, 1.0)
			_update_telegraph_payload(slam_r, progress)
			if _state_timer <= 0.0:
				_resolve_telegraph_end(slam_r, to_player)

		State.CHARGE_ATTACK:
			var charge_spd := (540.0 + float(_get_boss_tier()) * 55.0) if _enemy.is_boss else GUARDIAN_CHARGE_SPEED
			_enemy.velocity = _attack_dir * charge_spd
			if not _did_charge_hit and _enemy.global_position.distance_to(player.global_position) <= (46.0 if _enemy.is_boss else 38.0):
				_did_charge_hit = true
				DamageSystem.apply_hit(player, _enemy.attack_damage * (1.1 if _enemy.is_boss else 0.95), {
					"source": "boss_charge" if _enemy.is_boss else "guardian_charge",
					"hit_pos": player.global_position,
				})
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.RECOVER
				_state_timer = (1.05 * _get_boss_dur_scale(false)) if _enemy.is_boss else (bal.heavy_guardian_recover_duration * _enemy.cadence_scale)
				_cd_timer = (1.35 * _get_boss_dur_scale(false)) if _enemy.is_boss else (bal.heavy_guardian_attack_cooldown * _enemy.cadence_scale)

		State.COMBO_DASH:
			_enemy.telegraph_data.clear()
			var dash_spd := 620.0 + float(_get_boss_tier()) * 45.0
			_enemy.velocity = _attack_dir * dash_spd
			_state_timer -= delta
			if _state_timer <= 0.0 or dist <= 78.0:
				_enemy.velocity = Vector2.ZERO
				_combo_step = 1
				_start_telegraph(BossPattern.CLEAVE_DASH_CLEAVE, 0.56 * _get_boss_dur_scale(false), to_player, false)

		State.TRIPLE_SNIPER_TRACK:
			_enemy.turn_toward(to_player, delta, 1.25)
			_attack_dir = _enemy.facing_dir
			_enemy.velocity = _enemy.knockback_vel * 0.15
			_state_timer -= delta
			var p := 1.0 - clampf(_state_timer / maxf(0.01, _telegraph_total), 0.0, 1.0)
			_enemy.telegraph_data = {
				"type": "line",
				"dir": _attack_dir,
				"length": 980.0,
				"width": 26.0,
				"progress": p * 0.65,
				"locked": false,
			}
			if _state_timer <= 0.0:
				state = State.TRIPLE_SNIPER_LOCK
				_telegraph_total = (0.30 if _sniper_shots_left == 3 else 0.21) * _get_boss_dur_scale(false)
				_state_timer = _telegraph_total
				GameEvents.emit_sfx("skill_ready", 0.04)

		State.TRIPLE_SNIPER_LOCK:
			_enemy.velocity = _enemy.knockback_vel * 0.10
			_state_timer -= delta
			var lp := 1.0 - clampf(_state_timer / maxf(0.01, _telegraph_total), 0.0, 1.0)
			_enemy.telegraph_data = {
				"type": "line",
				"dir": _attack_dir,
				"length": 980.0,
				"width": 26.0,
				"progress": 0.65 + 0.35 * lp,
				"locked": true,
			}
			if _state_timer <= 0.0:
				_fire_boss_sniper_bolt()
				_sniper_shots_left -= 1
				_enemy.telegraph_data.clear()
				if _sniper_shots_left > 0:
					state = State.TRIPLE_SNIPER_TRACK
					_telegraph_total = _enemy.compute_attack_windup_duration(0.36, to_player)
					_state_timer = _telegraph_total
					_attack_dir = _enemy.facing_dir
					GameEvents.emit_sfx("enemy_telegraph_ranged", 0.06)
				else:
					state = State.RECOVER
					_state_timer = 1.05 * _get_boss_dur_scale(false)
					_cd_timer = 1.45 * _get_boss_dur_scale(false)

		State.RECOVER:
			_enemy.visual_jump_height = 0.0
			_enemy.turn_toward(to_player, delta, 0.24)
			_enemy.velocity = _enemy.knockback_vel * 0.35
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.MOVE

		State.WALL_STUN:
			_enemy.visual_jump_height = 0.0
			_enemy.is_stunned = true
			_enemy.telegraph_data.clear()
			# Cannot turn while dizzy from slamming into wall; sides & back stay wide open
			_enemy.velocity = _enemy.knockback_vel * 0.25
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enemy.is_stunned = false
				_cd_timer = bal.heavy_guardian_attack_cooldown * _enemy.cadence_scale
				state = State.MOVE

	if _enemy.is_inside_tree():
		_enemy.move_and_slide()
	else:
		_enemy.global_position += _enemy.velocity * delta
	var pre_clamp := _enemy.global_position
	MovementSystem.clamp_body_to_arena(_enemy, 32.0 if _enemy.is_boss else 28.0)

	# Detect Tank Wall-Crash self-stun when Bull-Rush slams into an arena boundary
	if state == State.CHARGE_ATTACK and not _enemy.is_boss:
		var hit_wall := (_enemy.is_inside_tree() and _enemy.is_on_wall()) or (_enemy.global_position.distance_to(pre_clamp) > 0.4)
		if hit_wall:
			_trigger_wall_stun(bal)


func _trigger_wall_stun(_bal: BalanceConfig) -> void:
	state = State.WALL_STUN
	_state_timer = WALL_STUN_DURATION
	_enemy.is_stunned = true
	_enemy.velocity = -_attack_dir * 95.0
	_enemy.telegraph_data.clear()
	GameEvents.emit_vfx("hit", _enemy.global_position + _attack_dir * 22.0, {"kind": "enemy_hit"})
	GameEvents.emit_sfx("boss_slam", 0.08)
	GameEvents.emit_shake(6.8, 0.22)


func _try_start_guardian_pattern(dist: float, to_player: Vector2, slam_r: float, bal: BalanceConfig) -> void:
	## HeavyGuardian ("Siege Bastion"): leads with Long Committed Bull-Rush + Wall-Crash stun
	## and Frontal Seismic Fissure Cone; Siege Slam circle fires ~20% of cycles (+0.5s slower).
	var can_face := not _enemy.needs_turn_to_face(to_player, 58.0)
	if dist > slam_r * 0.90 and dist <= 390.0 and can_face and (_guardian_cycle_idx % 2 == 0):
		_guardian_cycle_idx += 1
		var charge_windup := _enemy.compute_attack_windup_duration(1.10, to_player, false)
		_start_telegraph(BossPattern.CHARGE, charge_windup, to_player, false)
		return

	if dist <= 195.0:
		var slot := _guardian_cycle_idx % 5
		_guardian_cycle_idx += 1
		if slot == 4:
			# Rare slower Siege Slam circle (~1.75s base + turning penalty)
			var slam_windup := _enemy.compute_attack_windup_duration(bal.heavy_guardian_telegraph_duration, to_player, true)
			_start_telegraph(BossPattern.SLAM, slam_windup, to_player, true)
		elif can_face:
			# Primary tactical attack: Frontal Seismic Fissure Cone (flank behind!)
			var cone_windup := _enemy.compute_attack_windup_duration(1.12, to_player, false)
			_start_telegraph(BossPattern.SEISMIC_CONE, cone_windup, to_player, false)


func _get_hp_ratio() -> float:
	if _enemy == null or _enemy.max_health <= 0.0:
		return 1.0
	return clampf(_enemy.current_health / _enemy.max_health, 0.0, 1.0)


func _get_boss_tier() -> int:
	if _enemy == null or not _enemy.is_boss:
		return 0
	var hp_r := _get_hp_ratio()
	if hp_r <= 0.38:
		return 2
	if hp_r <= 0.70:
		return 1
	return 0


func _get_boss_dur_scale(is_circle: bool = false) -> float:
	var tier := _get_boss_tier()
	var base := _enemy.cadence_scale
	if tier >= 2:
		base *= 0.78 if is_circle else 0.74
	elif tier == 1:
		base *= 0.88 if is_circle else 0.86
	return base


func _check_hp_milestones() -> void:
	var tier := _get_boss_tier()
	if tier > _highest_milestone_triggered:
		_highest_milestone_triggered = tier
		_queued_milestone_attack = tier


func _try_start_boss_pattern(dist: float, to_player: Vector2) -> void:
	var dur_scale := _get_boss_dur_scale(false)
	var circle_scale := _get_boss_dur_scale(true)
	var variant := clampi(GameEvents.boss_variant, 0, 2)
	var can_face := not _enemy.needs_turn_to_face(to_player, 62.0)

	# Honor newly crossed HP-milestone signature attack first
	if _queued_milestone_attack > 0:
		var m := _queued_milestone_attack
		_queued_milestone_attack = 0
		if variant == GameConfig.BossVariant.APEX_CHIMERA:
			if m == 1:
				_begin_triple_sniper(to_player, dur_scale)
			else:
				_combo_step = 0
				_start_telegraph(BossPattern.CLEAVE_DASH_CLEAVE, _enemy.compute_attack_windup_duration(0.90 * dur_scale, to_player), to_player, false)
			return
		elif variant == GameConfig.BossVariant.VOID_EXECUTIONER:
			if m == 1:
				_start_telegraph(BossPattern.VOID_RING, _enemy.compute_attack_windup_duration(1.82 * circle_scale, to_player, true), to_player, true)
			else:
				_begin_execution_cage(to_player, dur_scale)
			return
		else:
			if m == 1:
				_start_telegraph(BossPattern.VOID_RING, _enemy.compute_attack_windup_duration(1.80 * circle_scale, to_player, true), to_player, true)
			else:
				_begin_execution_cage(to_player, dur_scale)
			return

	# Bounded anti-stall summon move if duel drags out & minion cap < 2
	var mgr := _enemy.get_parent()
	var minion_count: int = int(mgr.get_boss_summon_count()) if (mgr != null and mgr.has_method("get_boss_summon_count")) else 0
	if _summon_timer <= 0.0 and minion_count < 2 and _boss_cycle_idx >= 2:
		_start_telegraph(BossPattern.SUMMON, 1.30 * dur_scale, to_player, true)
		return

	# Directional gap-close leap when kiting far (requires facing roughly forward first)
	if dist > 275.0 and can_face and variant != GameConfig.BossVariant.VOID_EXECUTIONER and _boss_cycle_idx % 2 == 0:
		_boss_cycle_idx += 1
		state = State.GAP_JUMP
		_state_timer = BOSS_JUMP_DURATION
		_attack_dir = _enemy.facing_dir
		return

	# If player is directly behind Malakor, favor spinning/cage or wait to turn for directional combos
	if not can_face and variant == GameConfig.BossVariant.APEX_CHIMERA:
		return

	var choice := _boss_cycle_idx
	_boss_cycle_idx += 1

	match variant:
		GameConfig.BossVariant.APEX_CHIMERA:
			match choice % 6:
				0, 3:
					_combo_step = 0
					_start_telegraph(BossPattern.CLEAVE_DASH_CLEAVE, _enemy.compute_attack_windup_duration(0.95 * dur_scale, to_player), to_player, false)
				1:
					_begin_triple_sniper(to_player, dur_scale)
				2:
					state = State.GAP_JUMP
					_state_timer = BOSS_JUMP_DURATION
					_attack_dir = _enemy.facing_dir
				4:
					_start_telegraph(BossPattern.CHARGE, _enemy.compute_attack_windup_duration(1.05 * dur_scale, to_player), to_player, false)
				_: # ~17% Slam (+0.5s slower)
					_start_telegraph(BossPattern.SLAM, _enemy.compute_attack_windup_duration(1.75 * circle_scale, to_player, true), to_player, true)

		GameConfig.BossVariant.VOID_EXECUTIONER:
			match choice % 5:
				0:
					_start_telegraph(BossPattern.VOID_RING, _enemy.compute_attack_windup_duration(1.82 * circle_scale, to_player, true), to_player, true)
				1, 3:
					_begin_execution_cage(to_player, dur_scale)
				2:
					_start_telegraph(BossPattern.CLEAVE, _enemy.compute_attack_windup_duration(1.10 * dur_scale, to_player), to_player, false)
				_: # 20% Slam (+0.5s slower)
					_start_telegraph(BossPattern.SLAM, _enemy.compute_attack_windup_duration(1.80 * circle_scale, to_player, true), to_player, true)

		_: # COMBINED_REGENT (~17% Void Ring, ~17% Slam -> mostly directional/cage patterns!)
			match choice % 6:
				0:
					_combo_step = 0
					_start_telegraph(BossPattern.CLEAVE_DASH_CLEAVE, _enemy.compute_attack_windup_duration(0.96 * dur_scale, to_player), to_player, false)
				1:
					_begin_triple_sniper(to_player, dur_scale)
				2:
					_start_telegraph(BossPattern.VOID_RING, _enemy.compute_attack_windup_duration(1.82 * circle_scale, to_player, true), to_player, true)
				3:
					_start_telegraph(BossPattern.CHARGE, _enemy.compute_attack_windup_duration(1.12 * dur_scale, to_player), to_player, false)
				4:
					_begin_execution_cage(to_player, dur_scale)
				_:
					_start_telegraph(BossPattern.SLAM, _enemy.compute_attack_windup_duration(1.78 * circle_scale, to_player, true), to_player, true)


func _begin_triple_sniper(to_player: Vector2, dur_scale: float) -> void:
	_active_pattern = BossPattern.TRIPLE_SNIPER
	_sniper_shots_left = 3
	state = State.TRIPLE_SNIPER_TRACK
	_telegraph_total = _enemy.compute_attack_windup_duration(0.68 * dur_scale, to_player)
	_state_timer = _telegraph_total
	_attack_dir = _enemy.facing_dir
	GameEvents.emit_sfx("enemy_telegraph_ranged", 0.05)


func _begin_execution_cage(to_player: Vector2, dur_scale: float) -> void:
	_cage_center = _enemy.player.global_position if (_enemy.player != null and is_instance_valid(_enemy.player)) else _enemy.global_position
	_cage_base_angle = randf_range(0.0, PI * 0.25)
	_start_telegraph(BossPattern.EXECUTION_CAGE, _enemy.compute_attack_windup_duration(1.38 * dur_scale, to_player, true), to_player, true)


func _start_telegraph(pattern: BossPattern, duration: float, _to_player: Vector2, _is_non_directional: bool = false) -> void:
	_active_pattern = pattern
	_telegraph_total = maxf(0.25, duration)
	_state_timer = _telegraph_total
	# Preserves real facing_dir instead of snapping behind!
	_attack_dir = _enemy.facing_dir
	state = State.TELEGRAPH
	var slam_r := _enemy.balance.final_boss_slam_radius if (_enemy.is_boss and _enemy.balance != null) else (_enemy.balance.heavy_guardian_slam_radius if _enemy.balance != null else 165.0)
	_update_telegraph_payload(slam_r, 0.0)
	if pattern == BossPattern.SUMMON:
		GameEvents.emit_sfx("malakor_summon", 0.04)
	elif pattern in [BossPattern.CLEAVE, BossPattern.CLEAVE_DASH_CLEAVE, BossPattern.SEISMIC_CONE]:
		GameEvents.emit_sfx("enemy_telegraph_melee", 0.05)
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
		BossPattern.SEISMIC_CONE:
			_enemy.telegraph_data = {
				"type": "arc",
				"dir": _attack_dir,
				"radius": 195.0,
				"angle_deg": 88.0,
				"progress": progress,
			}
		BossPattern.CLEAVE, BossPattern.CLEAVE_DASH_CLEAVE:
			_enemy.telegraph_data = {
				"type": "arc",
				"dir": _attack_dir,
				"radius": 235.0,
				"angle_deg": 144.0,
				"progress": progress,
			}
		BossPattern.CHARGE:
			_enemy.telegraph_data = {
				"type": "line",
				"dir": _attack_dir,
				"length": 330.0 if _enemy.is_boss else (GUARDIAN_CHARGE_SPEED * GUARDIAN_CHARGE_DURATION),
				"width": 68.0 if _enemy.is_boss else 62.0,
				"progress": progress,
			}
		BossPattern.VOID_RING:
			_enemy.telegraph_data = {
				"type": "ring",
				"inner_radius": VOID_RING_INNER,
				"outer_radius": VOID_RING_OUTER,
				"progress": progress,
			}
		BossPattern.EXECUTION_CAGE:
			var offset := _cage_center - _enemy.global_position
			var locked := progress >= 0.65
			if not locked and _enemy.player != null and is_instance_valid(_enemy.player):
				_cage_center = _cage_center.lerp(_enemy.player.global_position, 0.03)
				offset = _cage_center - _enemy.global_position
			_enemy.telegraph_data = {
				"type": "cage",
				"origin_offset": offset,
				"base_angle": _cage_base_angle,
				"half_len": CAGE_BEAM_HALF_LEN,
				"width": CAGE_BEAM_WIDTH,
				"progress": progress,
				"locked": locked,
			}
		BossPattern.SUMMON:
			_enemy.telegraph_data = {
				"type": "summon",
				"radius": 92.0,
				"progress": progress,
			}


func _resolve_telegraph_end(slam_r: float, to_player: Vector2) -> void:
	var bal := _enemy.balance
	var dur_scale := _get_boss_dur_scale(false)
	_enemy.telegraph_data.clear()
	match _active_pattern:
		BossPattern.SLAM:
			_execute_slam(slam_r)
			state = State.RECOVER
			_state_timer = (1.05 * dur_scale) if _enemy.is_boss else (bal.heavy_guardian_recover_duration * _enemy.cadence_scale)
			_cd_timer = (1.55 * dur_scale) if _enemy.is_boss else (bal.heavy_guardian_attack_cooldown * _enemy.cadence_scale)
		BossPattern.SEISMIC_CONE:
			_execute_seismic_cone()
			state = State.RECOVER
			_state_timer = bal.heavy_guardian_recover_duration * _enemy.cadence_scale
			_cd_timer = bal.heavy_guardian_attack_cooldown * _enemy.cadence_scale
		BossPattern.CLEAVE:
			_execute_cleave()
			state = State.RECOVER
			_state_timer = 1.0 * dur_scale
			_cd_timer = 1.45 * dur_scale
		BossPattern.CLEAVE_DASH_CLEAVE:
			_execute_cleave()
			if _combo_step == 0:
				_attack_dir = _enemy.facing_dir.lerp(to_player, 0.35).normalized()
				_enemy.facing_dir = _attack_dir
				state = State.COMBO_DASH
				_state_timer = 0.22
				GameEvents.emit_sfx("dash", 0.05)
			else:
				_combo_step = 0
				state = State.RECOVER
				_state_timer = 1.15 * dur_scale
				_cd_timer = 1.50 * dur_scale
		BossPattern.CHARGE:
			state = State.CHARGE_ATTACK
			_state_timer = 0.52 if _enemy.is_boss else GUARDIAN_CHARGE_DURATION
			_did_charge_hit = false
			GameEvents.emit_sfx("enemy_attack")
		BossPattern.VOID_RING:
			_execute_void_ring()
			state = State.RECOVER
			_state_timer = 1.05 * dur_scale
			_cd_timer = 1.55 * dur_scale
		BossPattern.EXECUTION_CAGE:
			_execute_cage_burst()
			state = State.RECOVER
			_state_timer = 1.10 * dur_scale
			_cd_timer = 1.60 * dur_scale
		BossPattern.SUMMON:
			_execute_summon()
			state = State.RECOVER
			_state_timer = 0.85 * dur_scale
			_cd_timer = 1.65 * dur_scale
			_summon_timer = 14.5


func _execute_slam(slam_r: float) -> void:
	var player := _enemy.player
	if player != null and is_instance_valid(player):
		if _enemy.global_position.distance_to(player.global_position) <= slam_r:
			DamageSystem.apply_hit(player, _enemy.attack_damage, {"source": "heavy_slam", "hit_pos": player.global_position})
	GameEvents.emit_vfx("hit", _enemy.global_position, {"kind": "enemy_hit"})
	GameEvents.emit_sfx("boss_slam" if _enemy.is_boss else "enemy_attack")
	GameEvents.emit_shake(7.5 if _enemy.is_boss else 5.0, 0.18)

	if _enemy.projectile_parent != null and _enemy.balance != null:
		var count := (6 + _get_boss_tier() * 2) if _enemy.is_boss else 4
		for i in range(count):
			var dir := Vector2.RIGHT.rotated(float(i) * (TAU / float(count)) + (_attack_dir.angle() if not _enemy.is_boss else 0.0))
			var proj: Projectile = PROJECTILE_SCENE.instantiate()
			proj.global_position = _enemy.global_position + dir * 24.0
			_enemy.projectile_parent.add_child(proj)
			proj.configure({
				"direction": dir,
				"speed": 225.0 if _enemy.is_boss else 195.0,
				"max_range": 740.0 if _enemy.is_boss else 380.0,
				"is_player": false,
				"damage": _enemy.attack_damage * (0.65 if _enemy.is_boss else 0.55),
				"color": Color("#fbbf24") if _enemy.is_boss else Color("#f97316"),
				"trail_color": Color("#f59e0b") if _enemy.is_boss else Color("#ea580c"),
			})


func _execute_seismic_cone() -> void:
	var player := _enemy.player
	var bal := _enemy.balance
	if player != null and is_instance_valid(player) and bal != null:
		if CollisionSystem.is_target_in_cone(
			_enemy.global_position,
			_attack_dir,
			195.0,
			88.0,
			player.global_position,
			bal.player_hurtbox_radius
		):
			DamageSystem.apply_hit(player, _enemy.attack_damage * 0.95, {
				"source": "guardian_cone",
				"hit_pos": player.global_position,
			})
	if _enemy.projectile_parent != null:
		for ang_off in [-0.28, 0.0, 0.28]:
			var dir := _attack_dir.rotated(ang_off)
			var proj: Projectile = PROJECTILE_SCENE.instantiate()
			proj.global_position = _enemy.global_position + dir * 24.0
			_enemy.projectile_parent.add_child(proj)
			proj.configure({
				"direction": dir,
				"speed": 250.0,
				"max_range": 340.0,
				"is_player": false,
				"damage": _enemy.attack_damage * 0.55,
				"color": Color("#f97316"),
				"trail_color": Color("#fb923c"),
			})
	GameEvents.emit_vfx("hit", _enemy.global_position + _attack_dir * 75.0, {"kind": "enemy_hit"})
	GameEvents.emit_sfx("enemy_attack")
	GameEvents.emit_shake(5.2, 0.16)


func _execute_cleave() -> void:
	var player := _enemy.player
	var bal := _enemy.balance
	if player != null and is_instance_valid(player):
		if CollisionSystem.is_target_in_cone(
			_enemy.global_position,
			_attack_dir,
			235.0,
			144.0,
			player.global_position,
			bal.player_hurtbox_radius
		):
			DamageSystem.apply_hit(player, _enemy.attack_damage * 1.15, {
				"source": "boss_cleave",
				"hit_pos": player.global_position,
			})
	GameEvents.emit_vfx("hit", _enemy.global_position + _attack_dir * 96.0, {"kind": "enemy_hit"})
	GameEvents.emit_sfx("boss_slam", 0.06)
	GameEvents.emit_shake(6.2, 0.15)


func _fire_boss_sniper_bolt() -> void:
	if _enemy.projectile_parent == null or _enemy.balance == null:
		return
	var bal := _enemy.balance
	var proj: Projectile = PROJECTILE_SCENE.instantiate()
	proj.global_position = _enemy.global_position + _attack_dir * 28.0
	_enemy.projectile_parent.add_child(proj)
	proj.configure({
		"direction": _attack_dir,
		"speed": bal.sniper_bolt_speed * 1.12,
		"max_range": 1020.0,
		"is_player": false,
		"kind": "enemy_sniper",
		"damage": _enemy.attack_damage * 0.82,
		"color": Color("#fbbf24"),
		"trail_color": Color("#f43f5e"),
	})
	GameEvents.emit_sfx("enemy_attack", 0.08)
	GameEvents.emit_shake(4.5, 0.10)


func _execute_void_ring() -> void:
	var player := _enemy.player
	if player != null and is_instance_valid(player):
		var d := _enemy.global_position.distance_to(player.global_position)
		if d >= VOID_RING_INNER and d <= VOID_RING_OUTER:
			DamageSystem.apply_hit(player, _enemy.attack_damage * 1.25, {
				"source": "boss_void_ring",
				"hit_pos": player.global_position,
			})
	GameEvents.emit_vfx("hit", _enemy.global_position, {"kind": "mark_pop"})
	GameEvents.emit_sfx("boss_slam", 0.03)
	GameEvents.emit_shake(8.5, 0.22)


func _execute_cage_burst() -> void:
	var player := _enemy.player
	var bal := _enemy.balance
	if player != null and is_instance_valid(player) and bal != null:
		var hit_r := (CAGE_BEAM_WIDTH * 0.5) + bal.player_hurtbox_radius
		for i in range(4):
			var ang := _cage_base_angle + float(i) * (PI * 0.25)
			var dir := Vector2.RIGHT.rotated(ang)
			var a := _cage_center - dir * CAGE_BEAM_HALF_LEN
			var b := _cage_center + dir * CAGE_BEAM_HALF_LEN
			if CollisionSystem.segment_hits_circle(a, b, player.global_position, hit_r):
				DamageSystem.apply_hit(player, _enemy.attack_damage * 1.18, {
					"source": "boss_cage",
					"hit_pos": player.global_position,
				})
				break
	GameEvents.emit_vfx("hit", _cage_center, {"kind": "mark_pop"})
	GameEvents.emit_sfx("boss_slam", 0.05)
	GameEvents.emit_shake(8.0, 0.20)


func _execute_summon() -> void:
	var mgr := _enemy.get_parent()
	if mgr == null or not mgr.has_method("spawn_boss_minion"):
		return
	var tier := _get_boss_tier()
	if tier >= 1:
		mgr.spawn_boss_minion("void_cleaver", _enemy.global_position, _enemy.area_index)
		if mgr.get_boss_summon_count() < 2:
			mgr.spawn_boss_minion("melee_hunter", _enemy.global_position, _enemy.area_index)
	else:
		mgr.spawn_boss_minion("void_cleaver", _enemy.global_position, _enemy.area_index)
	GameEvents.emit_vfx("hit", _enemy.global_position, {"kind": "mark_pop"})
	GameEvents.emit_sfx("mark_apply", 0.04)
	GameEvents.emit_shake(5.0, 0.14)
