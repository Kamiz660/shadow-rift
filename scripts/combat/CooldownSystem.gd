@tool
class_name CooldownSystem
extends RefCounted

## Centralized ability cooldown and multi-charge tracker.
## Supports cooldown reduction, immediate resets (Dash on Marked pop),
## and temporary free-cast overrides (Blade Storm unlimited Dash).

var _slots: Dictionary = {}


func register_skill(skill_id: String, base_cooldown: float, max_charges: int = 1) -> void:
	var charges := maxi(1, max_charges)
	_slots[skill_id] = {
		"base_cooldown": maxf(0.05, base_cooldown),
		"max_charges": charges,
		"charges": charges,
		"remaining": 0.0,
		"free_cast": false,
	}


func set_base_cooldown(skill_id: String, base_cooldown: float) -> void:
	if not _slots.has(skill_id):
		return
	var slot: Dictionary = _slots[skill_id]
	slot["base_cooldown"] = maxf(0.05, base_cooldown)
	slot["remaining"] = minf(float(slot["remaining"]), float(slot["base_cooldown"]))


func set_free_cast(skill_id: String, enabled: bool) -> void:
	if not _slots.has(skill_id):
		return
	var slot: Dictionary = _slots[skill_id]
	slot["free_cast"] = enabled
	if enabled:
		slot["remaining"] = 0.0
		slot["charges"] = slot["max_charges"]


func is_free_cast(skill_id: String) -> bool:
	if not _slots.has(skill_id):
		return false
	return bool(_slots[skill_id]["free_cast"])


func can_cast(skill_id: String) -> bool:
	if not _slots.has(skill_id):
		return false
	var slot: Dictionary = _slots[skill_id]
	if bool(slot["free_cast"]):
		return true
	return int(slot["charges"]) > 0


func consume(skill_id: String, haste_mult: float = 1.0) -> void:
	if not _slots.has(skill_id):
		return
	var slot: Dictionary = _slots[skill_id]
	if bool(slot["free_cast"]):
		return
	var charges := int(slot["charges"])
	if charges <= 0:
		return
	slot["charges"] = charges - 1
	var effective_cd := float(slot["base_cooldown"]) / maxf(0.25, haste_mult)
	if float(slot["remaining"]) <= 0.0:
		slot["remaining"] = effective_cd


func trigger_cooldown(skill_id: String, haste_mult: float = 1.0) -> void:
	consume(skill_id, haste_mult)


func reduce_cooldown(skill_id: String, amount: float, haste_mult: float = 1.0) -> void:
	if not _slots.has(skill_id) or amount <= 0.0:
		return
	var slot: Dictionary = _slots[skill_id]
	var max_charges := int(slot["max_charges"])
	var charges := int(slot["charges"])
	if charges >= max_charges:
		return
	var rem := float(slot["remaining"]) - amount
	if rem <= 0.0:
		charges += 1
		slot["charges"] = charges
		if charges < max_charges:
			var effective_cd := float(slot["base_cooldown"]) / maxf(0.25, haste_mult)
			slot["remaining"] = maxf(0.0, effective_cd + rem)
		else:
			slot["remaining"] = 0.0
	else:
		slot["remaining"] = rem


func reset_cooldown(skill_id: String) -> void:
	if not _slots.has(skill_id):
		return
	var slot: Dictionary = _slots[skill_id]
	slot["charges"] = slot["max_charges"]
	slot["remaining"] = 0.0


func reset_all() -> void:
	for skill_id in _slots.keys():
		reset_cooldown(skill_id)


func tick(delta: float, haste_mult: float = 1.0) -> void:
	if delta <= 0.0:
		return
	for skill_id in _slots.keys():
		var slot: Dictionary = _slots[skill_id]
		if bool(slot["free_cast"]):
			slot["remaining"] = 0.0
			slot["charges"] = slot["max_charges"]
			continue
		var charges := int(slot["charges"])
		var max_charges := int(slot["max_charges"])
		if charges >= max_charges:
			slot["remaining"] = 0.0
			continue
		var rem := float(slot["remaining"]) - delta
		if rem <= 0.0:
			charges += 1
			slot["charges"] = charges
			if charges < max_charges:
				var effective_cd := float(slot["base_cooldown"]) / maxf(0.25, haste_mult)
				slot["remaining"] = maxf(0.0, effective_cd + rem)
			else:
				slot["remaining"] = 0.0
		else:
			slot["remaining"] = rem


func get_remaining(skill_id: String) -> float:
	if not _slots.has(skill_id):
		return 0.0
	return float(_slots[skill_id]["remaining"])


func get_charges(skill_id: String) -> int:
	if not _slots.has(skill_id):
		return 0
	return int(_slots[skill_id]["charges"])


func get_max_charges(skill_id: String) -> int:
	if not _slots.has(skill_id):
		return 1
	return int(_slots[skill_id]["max_charges"])


func get_cooldown_ratio(skill_id: String, haste_mult: float = 1.0) -> float:
	if not _slots.has(skill_id):
		return 0.0
	var slot: Dictionary = _slots[skill_id]
	if bool(slot["free_cast"]):
		return 0.0
	var effective_cd := float(slot["base_cooldown"]) / maxf(0.25, haste_mult)
	if effective_cd <= 0.001:
		return 0.0
	return clampf(float(slot["remaining"]) / effective_cd, 0.0, 1.0)
