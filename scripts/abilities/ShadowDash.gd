class_name ShadowDash
extends AbilityBase

## Skill 3 (Space / Shift): High-CD cursor-targeted dash with i-frames.
## Passing through a Marked enemy pops the Mark and immediately resets Dash CD.

var is_dashing: bool = false
var _dash_remaining: float = 0.0
var _dash_dir: Vector2 = Vector2.RIGHT
var _prev_pos: Vector2 = Vector2.ZERO
var _hit_enemy_ids: Dictionary = {}
var _reset_triggered_this_dash: bool = false
var _empower_triggered_this_dash: bool = false
var _reset_chain_count: int = 0
var _on_ult_gain: Callable


func set_ult_callback(cb: Callable) -> void:
	_on_ult_gain = cb


func _on_setup() -> void:
	skill_id = "skill_3"
	display_name = "Shadow Dash"
	key_label = "SPC"
	cooldown_system.register_skill(skill_id, balance.dash_cooldown, 1)


func activate(aim_pos: Vector2) -> bool:
	if is_dashing or not cooldown_system.can_cast(skill_id):
		return false

	_dash_dir = VectorUtils.safe_direction(player.global_position, aim_pos, Vector2.RIGHT)
	is_dashing = true
	_dash_remaining = balance.dash_duration
	_prev_pos = player.global_position
	_hit_enemy_ids.clear()
	_reset_triggered_this_dash = false
	_empower_triggered_this_dash = false

	cooldown_system.consume(skill_id, upgrade_manager.haste_mult)
	if player.has_method("grant_invulnerability"):
		player.grant_invulnerability(balance.dash_iframe_duration)

	GameEvents.emit_vfx("dash", player.global_position, {
		"dir": _dash_dir,
		"duration": balance.dash_duration,
		"chain": _reset_chain_count,
	})
	GameEvents.emit_sfx("dash")
	return true


func tick(delta: float) -> void:
	if not is_dashing:
		return

	var step_from := player.global_position
	player.velocity = _dash_dir * balance.dash_speed
	player.move_and_slide()
	MovementSystem.clamp_body_to_arena(player)
	var step_to := player.global_position

	_check_dash_hits(step_from, step_to)

	_dash_remaining -= delta
	if _dash_remaining <= 0.0:
		is_dashing = false
		player.velocity = Vector2.ZERO
		if not _reset_triggered_this_dash:
			_reset_chain_count = 0


func _check_dash_hits(from_pos: Vector2, to_pos: Vector2) -> void:
	var enemies := CollisionSystem.find_enemies_on_segment(
		get_enemies(),
		from_pos,
		to_pos,
		balance.dash_hit_radius
	)
	var has_echo := upgrade_manager.has_augment("dash_shadow_echo")
	var dmg_mult := upgrade_manager.damage_mult * (1.8 if has_echo else 1.0)

	for enemy in enemies:
		var eid: int = enemy.get_instance_id()
		if _hit_enemy_ids.has(eid):
			continue
		_hit_enemy_ids[eid] = true

		# Grant 1-hit Shadow Empowered basic-attack buff whenever dashing through ANY enemy
		if not _empower_triggered_this_dash and player.has_method("grant_dash_empower"):
			_empower_triggered_this_dash = true
			player.grant_dash_empower(balance.dash_empower_duration, balance.dash_empower_multiplier)

		var res := DamageSystem.resolve_dash_pass_through(
			enemy,
			balance,
			mark_system,
			cooldown_system,
			dmg_mult,
			upgrade_manager.mark_pop_mult
		)
		var enemy_pos := (enemy as Node2D).global_position
		if float(res["damage"]) > 0.0:
			DamageSystem.apply_hit(enemy, float(res["damage"]), {
				"source": "shadow_dash",
				"is_mark_pop": bool(res["mark_popped"]),
				"hit_pos": enemy_pos,
			})
		if bool(res["mark_popped"]):
			GameEvents.emit_vfx("hit", enemy_pos, {"kind": "mark_pop"})
			GameEvents.emit_sfx("mark_pop")
			GameEvents.emit_shake(6.5, 0.16)
			if not _reset_triggered_this_dash:
				_reset_triggered_this_dash = true
				_reset_chain_count += 1
				GameEvents.emit_sfx("dash_reset")
				GameEvents.dash_reset_triggered.emit()
				GameEvents.emit_vfx("dash", enemy_pos, {
					"dir": _dash_dir,
					"is_reset": true,
					"chain": _reset_chain_count,
				})
		elif has_echo:
			mark_system.apply_mark(enemy, balance.mark_duration, "shadow_echo")
			GameEvents.emit_sfx("mark_apply")

		if _on_ult_gain.is_valid():
			_on_ult_gain.call(float(res["ult_charge_gain"]))


func reset_state() -> void:
	is_dashing = false
	_dash_remaining = 0.0
	_reset_chain_count = 0
	_hit_enemy_ids.clear()
