@tool
class_name UpgradeManager
extends RefCounted

## Applies UpgradeData resources and exposes aggregated runtime multipliers.

signal upgrades_changed()

var _stacks: Dictionary = {}
var _applied: Array[UpgradeData] = []
var _augments: Dictionary = {}

var damage_mult: float = 1.0
var backstab_bonus_mult: float = 1.0
var move_speed_bonus: float = 0.0
var max_health_bonus: float = 0.0
var haste_mult: float = 1.0
var attack_speed_mult: float = 1.0
var mark_pop_mult: float = 1.0
var hunter_extra_charges: int = 0


func reset() -> void:
	_stacks.clear()
	_applied.clear()
	_augments.clear()
	_recompute()
	upgrades_changed.emit()


func apply_upgrade(upgrade: UpgradeData) -> void:
	if upgrade == null or upgrade.id.is_empty():
		return
	var current := int(_stacks.get(upgrade.id, 0))
	if upgrade.category != "heal" and current >= upgrade.max_stacks:
		return
	_stacks[upgrade.id] = current + 1
	_applied.append(upgrade)
	_recompute()
	upgrades_changed.emit()


func get_stack_count(upgrade_id: String) -> int:
	return int(_stacks.get(upgrade_id, 0))


func has_augment(augment_id: String) -> bool:
	return _augments.has(augment_id)


func get_applied_summary() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for uid in _stacks.keys():
		out.append({"id": uid, "stacks": int(_stacks[uid])})
	return out


func _recompute() -> void:
	damage_mult = 1.0
	backstab_bonus_mult = 1.0
	move_speed_bonus = 0.0
	max_health_bonus = 0.0
	haste_mult = 1.0
	attack_speed_mult = 1.0
	mark_pop_mult = 1.0
	hunter_extra_charges = 0
	_augments.clear()
	for upg in _applied:
		damage_mult += upg.damage_mult_add
		backstab_bonus_mult += upg.backstab_mult_add
		move_speed_bonus += upg.move_speed_add
		max_health_bonus += upg.max_health_add
		haste_mult += upg.haste_add
		attack_speed_mult += upg.attack_speed_mult_add
		mark_pop_mult += upg.mark_pop_mult_add
		hunter_extra_charges += upg.hunter_extra_charges
		for aug in upg.augments:
			_augments[aug] = true
