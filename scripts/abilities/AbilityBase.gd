class_name AbilityBase
extends RefCounted

## Base interface for all player abilities (Skill 1, Skill 2, Skill 3, Ult).

var skill_id: String = ""
var display_name: String = ""
var key_label: String = ""

var balance: BalanceConfig
var player: Node2D
var cooldown_system: CooldownSystem
var mark_system: MarkSystem
var upgrade_manager: UpgradeManager
var enemy_provider: Callable
var projectile_parent: Node


func setup(
	p_balance: BalanceConfig,
	p_player: Node2D,
	p_cooldowns: CooldownSystem,
	p_marks: MarkSystem,
	p_upgrades: UpgradeManager,
	p_enemy_provider: Callable,
	p_projectile_parent: Node
) -> void:
	balance = p_balance
	player = p_player
	cooldown_system = p_cooldowns
	mark_system = p_marks
	upgrade_manager = p_upgrades
	enemy_provider = p_enemy_provider
	projectile_parent = p_projectile_parent
	_on_setup()


func _on_setup() -> void:
	pass


func can_activate() -> bool:
	return cooldown_system != null and cooldown_system.can_cast(skill_id)


func activate(_aim_pos: Vector2) -> bool:
	return false


func tick(_delta: float) -> void:
	pass


func reset_state() -> void:
	pass


func get_enemies() -> Array:
	if enemy_provider.is_valid():
		return enemy_provider.call()
	return []


func get_slot_info() -> Dictionary:
	var cd_rem := cooldown_system.get_remaining(skill_id) if cooldown_system else 0.0
	var haste := upgrade_manager.haste_mult if upgrade_manager else 1.0
	return {
		"id": skill_id,
		"name": display_name,
		"key": key_label,
		"charges": cooldown_system.get_charges(skill_id) if cooldown_system else 1,
		"max_charges": cooldown_system.get_max_charges(skill_id) if cooldown_system else 1,
		"cooldown_remaining": cd_rem,
		"cooldown_ratio": cooldown_system.get_cooldown_ratio(skill_id, haste) if cooldown_system else 0.0,
		"free_cast": cooldown_system.is_free_cast(skill_id) if cooldown_system else false,
		"special_active": false,
	}
