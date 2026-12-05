class_name BladeStorm
extends AbilityBase

## Ult (R): Power-frenzy spinning blade aura around the player that deals AoE ticks
## AND temporarily removes Skill 3 (Shadow Dash) cooldown for its full duration.

const BLADE_STORM_SCENE := preload("res://scenes/effects/BladeStormEffect.tscn")

var is_active: bool = false
var remaining_time: float = 0.0
var _tick_timer: float = 0.0
var _aura_node: Node2D = null
var _consume_ult_cb: Callable


func set_consume_ult_callback(cb: Callable) -> void:
	_consume_ult_cb = cb


func _on_setup() -> void:
	skill_id = "ult"
	display_name = "Blade Storm"
	key_label = "R"
	cooldown_system.register_skill(skill_id, 0.5, 1)


func can_activate() -> bool:
	return not is_active


func activate(_aim_pos: Vector2) -> bool:
	if is_active:
		return false
	if _consume_ult_cb.is_valid() and not bool(_consume_ult_cb.call()):
		return false

	is_active = true
	remaining_time = balance.blade_storm_duration
	_tick_timer = 0.0
	cooldown_system.set_free_cast("skill_3", true)
	_spawn_aura()

	GameEvents.emit_sfx("blade_storm_start")
	GameEvents.emit_shake(7.0, 0.25)
	return true


func tick(delta: float) -> void:
	if not is_active:
		return

	remaining_time -= delta
	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = balance.blade_storm_tick_interval
		_deal_aura_tick()

	if remaining_time <= 0.0:
		_end_storm()


func _deal_aura_tick() -> void:
	var hits := CollisionSystem.find_enemies_in_radius(
		get_enemies(),
		player.global_position,
		balance.blade_storm_radius
	)
	if hits.is_empty():
		return
	var dmg := balance.blade_storm_damage_per_tick * upgrade_manager.damage_mult
	for enemy in hits:
		DamageSystem.apply_hit(enemy, dmg, {
			"source": "blade_storm",
			"hit_pos": (enemy as Node2D).global_position,
		})
	GameEvents.emit_sfx("blade_storm_tick", 0.12)
	if hits.size() >= 2 and randf() < 0.45:
		GameEvents.emit_sfx("parry_light", 0.08)


func _spawn_aura() -> void:
	_despawn_aura()
	var aura := BLADE_STORM_SCENE.instantiate() as Node2D
	if aura == null:
		return
	player.add_child(aura)
	if aura.has_method("configure"):
		aura.configure(balance.blade_storm_radius, balance.blade_storm_duration)
	_aura_node = aura


func _despawn_aura() -> void:
	if _aura_node != null and is_instance_valid(_aura_node):
		_aura_node.queue_free()
	_aura_node = null


func _end_storm() -> void:
	is_active = false
	remaining_time = 0.0
	cooldown_system.set_free_cast("skill_3", false)
	_despawn_aura()


func reset_state() -> void:
	if is_active:
		_end_storm()


func get_slot_info() -> Dictionary:
	var info := super.get_slot_info()
	info["special_active"] = is_active
	info["active_remaining"] = remaining_time
	return info
