@tool
class_name DamageSystem
extends RefCounted

## Single source of truth for damage, close-range stab, backstab cone math,
## and Skill 3 Dash vs Marked enemy pop resolution.


static func compute_normal_attack(
	balance: BalanceConfig,
	attacker_pos: Vector2,
	target_pos: Vector2,
	target_facing: Vector2,
	damage_mult: float = 1.0,
	backstab_bonus_mult: float = 1.0,
	dash_empower_mult: float = 1.0
) -> Dictionary:
	var dist := attacker_pos.distance_to(target_pos)
	var is_stab := dist <= balance.normal_stab_range
	var is_backstab := is_stab and VectorUtils.is_in_rear_cone(
		attacker_pos,
		target_pos,
		target_facing,
		balance.backstab_cone_angle_deg
	)
	var amount := balance.normal_attack_damage * damage_mult * dash_empower_mult
	if is_backstab:
		amount *= balance.backstab_multiplier * backstab_bonus_mult
	elif is_stab:
		amount *= balance.normal_stab_multiplier
	return {
		"amount": amount,
		"is_stab": is_stab,
		"is_backstab": is_backstab,
		"is_empowered": dash_empower_mult > 1.01,
		"distance": dist,
	}


static func compute_hunter_dagger_damage(
	balance: BalanceConfig,
	is_target_marked: bool,
	damage_mult: float = 1.0
) -> float:
	var amount := balance.hunter_dagger_damage * damage_mult
	if is_target_marked:
		amount *= balance.hunter_dagger_marked_bonus_multiplier
	return amount


static func resolve_dash_pass_through(
	enemy: Node,
	balance: BalanceConfig,
	mark_system: MarkSystem,
	cooldown_system: CooldownSystem,
	damage_mult: float = 1.0,
	mark_pop_mult: float = 1.0
) -> Dictionary:
	var popped := mark_system.pop_mark(enemy)
	var damage := balance.dash_base_damage * damage_mult
	var ult_gain := balance.ult_charge_per_hit
	if popped:
		damage += balance.mark_pop_burst_damage * mark_pop_mult
		ult_gain += balance.mark_pop_ult_charge
		cooldown_system.reduce_cooldown("skill_1", balance.mark_pop_cooldown_reduction)
		cooldown_system.reduce_cooldown("skill_2", balance.mark_pop_cooldown_reduction)
		cooldown_system.reset_cooldown("skill_3")
	return {
		"damage": damage,
		"mark_popped": popped,
		"dash_reset": popped,
		"ult_charge_gain": ult_gain,
	}


static func apply_hit(target: Node, amount: float, meta: Dictionary = {}) -> float:
	if target == null or not is_instance_valid(target):
		return 0.0
	if target.has_method("is_dead") and target.is_dead():
		return 0.0
	var dealt := amount
	if target.has_method("take_damage"):
		dealt = float(target.take_damage(amount, meta))
	var hit_pos := Vector2.ZERO
	if meta.has("hit_pos"):
		hit_pos = meta["hit_pos"]
	elif target is Node2D:
		hit_pos = (target as Node2D).global_position
	var is_backstab := bool(meta.get("is_backstab", false))
	var is_mark_pop := bool(meta.get("is_mark_pop", false))
	var bus := _get_event_bus()
	if bus != null:
		bus.damage_dealt.emit(target, dealt, is_backstab, is_mark_pop, hit_pos)
	return dealt


static func _get_event_bus() -> Node:
	if Engine.is_editor_hint():
		return null
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	return tree.root.get_node_or_null("GameEvents")
