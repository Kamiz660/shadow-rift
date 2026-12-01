class_name AbilityManager
extends Node

## Owns all player abilities, CooldownSystem, MarkSystem, and persistent Ult charge.

var balance: BalanceConfig
var upgrade_manager: UpgradeManager
var cooldown_system := CooldownSystem.new()
var mark_system := MarkSystem.new()

var rift_dagger := RiftDagger.new()
var hunter_dagger := HunterDagger.new()
var shadow_dash := ShadowDash.new()
var blade_storm := BladeStorm.new()

var ult_charge: float = 0.0
var _player: Node2D
var _enemy_provider: Callable
var _projectile_parent: Node


func initialize(
	p_balance: BalanceConfig,
	p_player: Node2D,
	p_upgrades: UpgradeManager,
	p_enemy_provider: Callable,
	p_projectile_parent: Node,
	initial_ult_charge: float = 0.0
) -> void:
	balance = p_balance
	_player = p_player
	upgrade_manager = p_upgrades
	_enemy_provider = p_enemy_provider
	_projectile_parent = p_projectile_parent

	rift_dagger.setup(balance, _player, cooldown_system, mark_system, upgrade_manager, _enemy_provider, _projectile_parent)
	hunter_dagger.setup(balance, _player, cooldown_system, mark_system, upgrade_manager, _enemy_provider, _projectile_parent)
	shadow_dash.setup(balance, _player, cooldown_system, mark_system, upgrade_manager, _enemy_provider, _projectile_parent)
	shadow_dash.set_ult_callback(add_ult_charge)
	blade_storm.setup(balance, _player, cooldown_system, mark_system, upgrade_manager, _enemy_provider, _projectile_parent)
	blade_storm.set_consume_ult_callback(_try_consume_ult)

	ult_charge = clampf(initial_ult_charge, 0.0, balance.ult_charge_required)
	_emit_ult_state()


func tick(delta: float) -> void:
	var haste := upgrade_manager.haste_mult if upgrade_manager else 1.0
	cooldown_system.tick(delta, haste)
	mark_system.tick(delta)
	rift_dagger.tick(delta)
	hunter_dagger.tick(delta)
	shadow_dash.tick(delta)
	blade_storm.tick(delta)
	if blade_storm.is_active:
		_emit_ult_state()


func try_cast_skill_1(aim_pos: Vector2) -> bool:
	return rift_dagger.activate(aim_pos)


func try_cast_skill_2(aim_pos: Vector2) -> bool:
	return hunter_dagger.activate(aim_pos)


func try_cast_skill_3(aim_pos: Vector2) -> bool:
	return shadow_dash.activate(aim_pos)


func try_cast_ult(aim_pos: Vector2) -> bool:
	var ok := blade_storm.activate(aim_pos)
	if ok:
		_emit_ult_state()
	return ok


func add_ult_charge(amount: float) -> void:
	if balance == null or blade_storm.is_active or amount <= 0.0:
		return
	var prev := ult_charge
	ult_charge = clampf(ult_charge + amount, 0.0, balance.ult_charge_required)
	if ult_charge != prev:
		SaveSystem.save_ult_charge(ult_charge)
		_emit_ult_state()


func _try_consume_ult() -> bool:
	if balance == null or ult_charge < balance.ult_charge_required - 0.01:
		return false
	ult_charge = 0.0
	SaveSystem.save_ult_charge(0.0)
	_emit_ult_state()
	return true


func _emit_ult_state() -> void:
	if balance == null:
		return
	GameEvents.ult_charge_changed.emit(ult_charge, balance.ult_charge_required, blade_storm.is_active)


func reset_between_areas() -> void:
	rift_dagger.reset_state()
	shadow_dash.reset_state()
	blade_storm.reset_state()
	cooldown_system.reset_all()
	mark_system.clear_all()
	_emit_ult_state()


func get_hud_slots() -> Array[Dictionary]:
	var slots: Array[Dictionary] = [
		rift_dagger.get_slot_info(),
		hunter_dagger.get_slot_info(),
		shadow_dash.get_slot_info(),
		blade_storm.get_slot_info(),
	]
	slots[3]["ult_ready"] = balance != null and ult_charge >= balance.ult_charge_required - 0.01
	return slots
