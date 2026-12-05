class_name RiftDagger
extends AbilityBase

## Skill 1 (Q): Fast throw that decelerates with distance with a lighter trail
## until dropping cleanly onto the floor as an interactive Rift Blade with a clear AoE ring.
## - Press Q again (mid-flight or once dropped) to blink there + slight inertia slide + grab AoE slash.
## - Walk over the dropped blade's AoE zone to grab it on foot with the same AoE slash & 40% CD refund.

const RIFT_DAGGER_SCENE := preload("res://scenes/entities/RiftDaggerProjectile.tscn")

var active_dagger: RiftDaggerObject = null


func _on_setup() -> void:
	skill_id = "skill_1"
	display_name = "Rift Blade"
	key_label = "Q"
	cooldown_system.register_skill(skill_id, balance.rift_dagger_cooldown, 1)


func can_activate() -> bool:
	if active_dagger != null and is_instance_valid(active_dagger):
		return true
	return super.can_activate()


func tick(_delta: float) -> void:
	if active_dagger == null or not is_instance_valid(active_dagger):
		return
	if player == null or not is_instance_valid(player):
		return
	if active_dagger.can_collect_on_foot(player.global_position):
		_collect_on_foot()


func activate(aim_pos: Vector2) -> bool:
	if active_dagger != null and is_instance_valid(active_dagger):
		_execute_blink()
		return true

	if not cooldown_system.can_cast(skill_id):
		return false

	_throw_dagger(aim_pos)
	return true


func _throw_dagger(aim_pos: Vector2) -> void:
	if projectile_parent == null:
		return
	var dir := VectorUtils.safe_direction(player.global_position, aim_pos, Vector2.RIGHT)
	var dagger: RiftDaggerObject = RIFT_DAGGER_SCENE.instantiate()
	dagger.global_position = player.global_position + dir * 20.0
	projectile_parent.add_child(dagger)
	var dmg := balance.rift_dagger_damage * upgrade_manager.damage_mult
	var aoe_r := _get_spin_radius()
	dagger.launch(dir, balance, player, mark_system, dmg, aoe_r)
	dagger.expired_without_blink.connect(_on_dagger_expired)
	active_dagger = dagger
	GameEvents.emit_sfx("rift_throw")


func _get_spin_radius() -> float:
	var has_shockwave := upgrade_manager != null and upgrade_manager.has_augment("rift_blink_shockwave")
	return balance.rift_spin_radius * (1.25 if has_shockwave else 1.0)


func _execute_blink() -> void:
	_collect_blade(true)


func _collect_on_foot() -> void:
	_collect_blade(false)


func _collect_blade(from_teleport: bool) -> void:
	var dagger := active_dagger
	active_dagger = null
	if dagger == null or not is_instance_valid(dagger):
		return

	var old_pos := player.global_position
	var grab_pos := dagger.global_position
	var slide_dir: Vector2 = dagger.get_throw_direction()
	if slide_dir.length_squared() < 0.01:
		slide_dir = Vector2.RIGHT

	if from_teleport:
		var dest := dagger.get_blink_destination(balance.rift_blink_behind_offset)
		dest = VectorUtils.clamp_to_rect(dest, GameConfig.ARENA_RECT, 20.0)
		if not Engine.is_editor_hint():
			GameEvents.emit_vfx("teleport", old_pos, {"to": dest, "phase": "leave"})
		player.global_position = dest
		grab_pos = dest
		if player.has_method("apply_impulse"):
			var move_dir := Vector2.ZERO
			if not Engine.is_editor_hint():
				move_dir = Input.get_vector("move_left", "move_right", "move_up", "move_down")
			var inertia_dir := move_dir.normalized() if move_dir.length_squared() > 0.05 else slide_dir.normalized()
			player.apply_impulse(inertia_dir * balance.rift_teleport_slide_speed, balance.rift_teleport_slide_duration)
		if dagger.stuck_enemy != null and is_instance_valid(dagger.stuck_enemy):
			var stuck := dagger.stuck_enemy as Node2D
			if player.has_method("face_towards"):
				player.face_towards(stuck.global_position)

	# Balanced lower AoE collection slash around blade (Q never applies Marks)
	var has_shockwave := upgrade_manager != null and upgrade_manager.has_augment("rift_blink_shockwave")
	var spin_radius := _get_spin_radius()
	var dmg_mult := upgrade_manager.damage_mult if upgrade_manager else 1.0
	var spin_dmg := balance.rift_spin_damage * dmg_mult * (1.45 if has_shockwave else 1.0)
	var hits := CollisionSystem.find_enemies_in_radius(get_enemies(), grab_pos, spin_radius)
	for enemy in hits:
		var enemy_pos := (enemy as Node2D).global_position
		DamageSystem.apply_hit(enemy, spin_dmg, {
			"source": "rift_spin",
			"hit_pos": enemy_pos,
			"attacker_pos": grab_pos,
		})
		if enemy.has_method("apply_knockback"):
			var push_dir := VectorUtils.safe_direction(grab_pos, enemy_pos)
			enemy.apply_knockback(push_dir * (260.0 if has_shockwave else 155.0))

	if player.has_method("trigger_spin_slash"):
		player.trigger_spin_slash()
	if not Engine.is_editor_hint():
		if from_teleport:
			GameEvents.emit_vfx("teleport", grab_pos, {"from": old_pos, "phase": "arrive", "shockwave": has_shockwave})
			GameEvents.emit_sfx("rift_blink")
		GameEvents.emit_vfx("rift_spin", grab_pos, {"radius": spin_radius, "shockwave": has_shockwave})
		GameEvents.emit_sfx("rift_spin")
		GameEvents.emit_shake(5.2 if not hits.is_empty() else 3.8, 0.12)

	dagger.queue_free()
	var haste := upgrade_manager.haste_mult if upgrade_manager else 1.0
	cooldown_system.trigger_cooldown(skill_id, haste)
	if not from_teleport and balance.rift_pickup_cooldown_refund > 0.0:
		var effective_cd := balance.rift_dagger_cooldown / maxf(0.25, haste)
		cooldown_system.reduce_cooldown(skill_id, effective_cd * balance.rift_pickup_cooldown_refund, haste)


func _on_dagger_expired() -> void:
	active_dagger = null
	var haste := upgrade_manager.haste_mult if upgrade_manager else 1.0
	cooldown_system.trigger_cooldown(skill_id, haste)


func reset_state() -> void:
	if active_dagger != null and is_instance_valid(active_dagger):
		active_dagger.queue_free()
	active_dagger = null


func get_slot_info() -> Dictionary:
	var info := super.get_slot_info()
	info["special_active"] = active_dagger != null and is_instance_valid(active_dagger)
	return info
