class_name HunterDagger
extends AbilityBase

## Skill 2 (E): Piercing straight-line dagger holding up to 2 charges (expandable).
## Applies Mark on every enemy hit and deals bonus damage to already-Marked targets.

const PROJECTILE_SCENE := preload("res://scenes/entities/Projectile.tscn")


func _on_setup() -> void:
	skill_id = "skill_2"
	display_name = "Hunter Dagger"
	key_label = "E"
	cooldown_system.register_skill(
		skill_id,
		balance.hunter_dagger_cooldown,
		balance.hunter_dagger_max_charges
	)


func tick(_delta: float) -> void:
	var desired_max := balance.hunter_dagger_max_charges + upgrade_manager.hunter_extra_charges
	if cooldown_system.get_max_charges(skill_id) != desired_max:
		cooldown_system.register_skill(skill_id, balance.hunter_dagger_cooldown, desired_max)


func activate(aim_pos: Vector2) -> bool:
	if not cooldown_system.can_cast(skill_id) or projectile_parent == null:
		return false

	var dir := VectorUtils.safe_direction(player.global_position, aim_pos, Vector2.RIGHT)
	var proj: Projectile = PROJECTILE_SCENE.instantiate()
	proj.global_position = player.global_position + dir * 18.0
	projectile_parent.add_child(proj)
	proj.configure({
		"direction": dir,
		"speed": balance.hunter_dagger_speed,
		"max_range": balance.hunter_dagger_max_range,
		"is_player": true,
		"pierce": true,
		"kind": "hunter",
		"attacker": player,
		"balance": balance,
		"mark_system": mark_system,
		"upgrade_manager": upgrade_manager,
		"color": Color("#a855f7"),
		"trail_color": Color("#38bdf8"),
	})

	cooldown_system.consume(skill_id, upgrade_manager.haste_mult)
	GameEvents.player_shot_fired.emit("hunter")
	GameEvents.emit_sfx("hunter_throw")
	return true
