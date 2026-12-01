class_name RiftDagger
extends AbilityBase

## Skill 1 (Q): Throw a dagger that sticks into the hit enemy (or ground).
## Press Q again before it expires to blink behind/onto it and apply Mark.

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

	GameEvents.emit_vfx("teleport", old_pos, {"to": dest, "phase": "leave"})
	player.global_position = dest
	if dagger.stuck_enemy != null and is_instance_valid(dagger.stuck_enemy):
		var stuck := dagger.stuck_enemy as Node2D
		if player.has_method("face_towards"):
			player.face_towards(stuck.global_position)
		mark_system.apply_mark(stuck, balance.mark_duration, "rift_blink")
		GameEvents.emit_sfx("mark_apply")

	for enemy in CollisionSystem.find_enemies_in_radius(get_enemies(), dest, balance.rift_blink_mark_radius):
		mark_system.apply_mark(enemy, balance.mark_duration, "rift_blink_aoe")
		if upgrade_manager.has_augment("rift_blink_shockwave"):
			var shock_dmg := balance.rift_dagger_damage * 1.65 * upgrade_manager.damage_mult
			DamageSystem.apply_hit(enemy, shock_dmg, {"source": "rift_shockwave", "hit_pos": (enemy as Node2D).global_position})
			if enemy.has_method("apply_knockback"):
				var push_dir := VectorUtils.safe_direction(dest, (enemy as Node2D).global_position)
				enemy.apply_knockback(push_dir * 340.0)

	GameEvents.emit_vfx("teleport", dest, {"from": old_pos, "phase": "arrive", "shockwave": upgrade_manager.has_augment("rift_blink_shockwave")})
	GameEvents.emit_sfx("rift_blink")
	GameEvents.emit_shake(5.5, 0.12)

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
