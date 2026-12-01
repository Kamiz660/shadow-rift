class_name EnemyManager
extends Node2D

## Spawns, tracks, and cleans up active enemies and optional HealPickup drops.

signal all_enemies_cleared()

const ARCHETYPE_SCENES := {
	"melee_hunter": preload("res://scenes/enemies/MeleeHunter.tscn"),
	"ranged_shooter": preload("res://scenes/enemies/RangedShooter.tscn"),
	"heavy_guardian": preload("res://scenes/enemies/HeavyGuardian.tscn"),
}
const HEAL_PICKUP_SCENE := preload("res://scenes/entities/HealPickup.tscn")

var balance: BalanceConfig
var mark_system: MarkSystem
var player: Node2D
var projectile_parent: Node
var pickup_parent: Node

var _active: Array[EnemyBase] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func setup(p_balance: BalanceConfig, p_marks: MarkSystem, p_player: Node2D, p_proj_parent: Node, p_pickup_parent: Node) -> void:
	balance = p_balance
	mark_system = p_marks
	player = p_player
	projectile_parent = p_proj_parent
	pickup_parent = p_pickup_parent


func spawn_wave(specs: Array[Dictionary], area_index: int) -> void:
	for spec in specs:
		var arch := str(spec.get("archetype", "melee_hunter"))
		var is_boss := bool(spec.get("is_boss", false))
		var pos := _pick_safe_spawn_position()
		spawn_enemy(arch, pos, area_index, is_boss)


func spawn_enemy(archetype: String, world_pos: Vector2, area_index: int, is_boss: bool = false) -> EnemyBase:
	if not ARCHETYPE_SCENES.has(archetype):
		return null
	var packed: PackedScene = ARCHETYPE_SCENES[archetype]
	var enemy: EnemyBase = packed.instantiate()
	enemy.global_position = world_pos
	add_child(enemy)
	enemy.initialize(balance, mark_system, player, projectile_parent, area_index, is_boss)
	enemy.died.connect(_on_enemy_died)
	_active.append(enemy)
	if is_boss:
		GameEvents.boss_spawned.emit(enemy, "The Fractured Warden")
	return enemy


func get_active_enemies() -> Array:
	var valid: Array = []
	for e in _active:
		if e != null and is_instance_valid(e) and not e.is_dead():
			valid.append(e)
	return valid


func clear_all() -> void:
	for e in _active:
		if e != null and is_instance_valid(e):
			e.queue_free()
	_active.clear()


func _on_enemy_died(enemy: EnemyBase, world_pos: Vector2) -> void:
	_active.erase(enemy)
	if balance != null and pickup_parent != null and _rng.randf() <= balance.heal_drop_chance:
		var orb: HealPickup = HEAL_PICKUP_SCENE.instantiate()
		orb.global_position = world_pos
		orb.heal_amount = balance.heal_pickup_amount
		pickup_parent.call_deferred("add_child", orb)
	if get_active_enemies().is_empty():
		all_enemies_cleared.emit()


func _pick_safe_spawn_position() -> Vector2:
	var r := GameConfig.ARENA_RECT.grow(-48.0)
	for _attempt in range(12):
		var candidate := Vector2(
			_rng.randf_range(r.position.x, r.position.x + r.size.x),
			_rng.randf_range(r.position.y, r.position.y + r.size.y)
		)
		if player == null or not is_instance_valid(player) or candidate.distance_to(player.global_position) >= 220.0:
			return candidate
	return r.position + Vector2(r.size.x * 0.85, r.size.y * 0.5)
