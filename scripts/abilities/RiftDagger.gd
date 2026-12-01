class_name RiftDagger
extends AbilityBase

## Skill 1 (Q): Movement-focused dagger that sticks into the hit enemy (or ground).
## Press Q again before it expires to blink behind (if on an enemy) / onto it
## and unleash a 360-degree spinning arrival blade attack (never applies Marks).

const RIFT_DAGGER_SCENE := preload("res://scenes/entities/RiftDaggerProjectile.tscn")

var active_dagger: RiftDaggerObject = null


func _on_setup() -> void:
	skill_id = "skill_1"
	display_name = "Rift Dagger"
	key_label = "Q"
	cooldown_system.register_skill(skill_id, balance.rift_dagger_cooldown, 1)


func can_activate() -> bool:
	if active_dagger != null and is_instance_valid(active_dagger):
		return true
	return super.can_activate()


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
	dagger.global_position = player.global_position + dir * 18.0
	projectile_parent.add_child(dagger)
	var dmg := balance.rift_dagger_damage * upgrade_manager.damage_mult
	dagger.launch(dir, balance, player, mark_system, dmg)
	dagger.expired_without_blink.connect(_on_dagger_expired)
	active_dagger = dagger
	GameEvents.emit_sfx("rift_throw")


func _execute_blink() -> void:
	var dagger := active_dagger
	active_dagger = null
	if dagger == null or not is_instance_valid(dagger):
		return

	var old_pos := player.global_position
	var dest := dagger.get_blink_destination(balance.rift_blink_behind_offset)
	dest = VectorUtils.clamp_to_rect(dest, GameConfig.ARENA_RECT, 20.0)

	if not Engine.is_editor_hint():
		GameEvents.emit_vfx("teleport", old_pos, {"to": dest, "phase": "leave"})
	player.global_position = dest
	if dagger.stuck_enemy != null and is_instance_valid(dagger.stuck_enemy):
		var stuck := dagger.stuck_enemy as Node2D
		if player.has_method("face_towards"):
			player.face_towards(stuck.global_position)

	# 360-degree spinning retrieval attack around arrival (Q does NOT apply Marks)
	var has_shockwave := upgrade_manager.has_augment("rift_blink_shockwave")
	var spin_radius := balance.rift_spin_radius * (1.25 if has_shockwave else 1.0)
	var spin_dmg := balance.rift_spin_damage * upgrade_manager.damage_mult * (1.55 if has_shockwave else 1.0)
	var hits := CollisionSystem.find_enemies_in_radius(get_enemies(), dest, spin_radius)
	for enemy in hits:
		var enemy_pos := (enemy as Node2D).global_position
		DamageSystem.apply_hit(enemy, spin_dmg, {
			"source": "rift_spin",
			"hit_pos": enemy_pos,
		})
		if enemy.has_method("apply_knockback"):
			var push_dir := VectorUtils.safe_direction(dest, enemy_pos)
			enemy.apply_knockback(push_dir * (340.0 if has_shockwave else 185.0))

	if player.has_method("trigger_spin_slash"):
		player.trigger_spin_slash()
	if not Engine.is_editor_hint():
		GameEvents.emit_vfx("teleport", dest, {"from": old_pos, "phase": "arrive", "shockwave": has_shockwave})
		GameEvents.emit_vfx("rift_spin", dest, {"radius": spin_radius, "shockwave": has_shockwave})
		GameEvents.emit_sfx("rift_blink")
		GameEvents.emit_sfx("rift_spin")
		GameEvents.emit_shake(6.2 if not hits.is_empty() else 4.5, 0.14)

	dagger.queue_free()
	cooldown_system.trigger_cooldown(skill_id, upgrade_manager.haste_mult)


func _on_dagger_expired() -> void:
	active_dagger = null
	cooldown_system.trigger_cooldown(skill_id, upgrade_manager.haste_mult)


func reset_state() -> void:
	if active_dagger != null and is_instance_valid(active_dagger):
		active_dagger.queue_free()
	active_dagger = null


func get_slot_info() -> Dictionary:
	var info := super.get_slot_info()
	info["special_active"] = active_dagger != null and is_instance_valid(active_dagger)
	return info
