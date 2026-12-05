class_name EnemyManager
extends Node2D

## Spawns, tracks, and cleans up active enemies and optional HealPickup drops.

signal all_enemies_cleared()

const ARCHETYPE_SCENES := {
	"melee_hunter": preload("res://scenes/enemies/MeleeHunter.tscn"),
	"ranged_shooter": preload("res://scenes/enemies/RangedShooter.tscn"),
	"void_cleaver": preload("res://scenes/enemies/VoidCleaver.tscn"),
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
var _spawn_generation: int = 0
var _pending_spawns: int = 0


func _ready() -> void:
	_rng.randomize()


func setup(p_balance: BalanceConfig, p_marks: MarkSystem, p_player: Node2D, p_proj_parent: Node, p_pickup_parent: Node) -> void:
	balance = p_balance
	mark_system = p_marks
	player = p_player
	projectile_parent = p_proj_parent
	pickup_parent = p_pickup_parent


func compute_encirclement_spawn_positions(specs: Array[Dictionary]) -> Array[Vector2]:
	## Computes multi-directional encircling positions framing the player so enemies
	## converge naturally from surrounding flanks instead of clustering randomly.
	var positions: Array[Vector2] = []
	var count := specs.size()
	if count <= 0:
		return positions

	var bounds := GameConfig.ARENA_RECT.grow(-44.0)
	var center := player.global_position if (player != null and is_instance_valid(player)) else GameConfig.ARENA_RECT.get_center()
	var base_ang := _rng.randf_range(0.0, TAU)

	# Alternating opposite-angle slot order so encirclement closes from all sides
	var slot_order: Array[int] = []
	var left := 0
	var right := count - 1
	while left <= right:
		slot_order.append(left)
		if right != left:
			slot_order.append(right)
		left += 1
		right -= 1

	for i in range(count):
		var spec := specs[i]
		var arch := str(spec.get("archetype", "melee_hunter"))
		var is_boss := bool(spec.get("is_boss", false))
		if is_boss:
			var side_dir := -1.0 if center.x > GameConfig.ARENA_RECT.get_center().x else 1.0
			var boss_pos := Vector2(
				center.x + side_dir * 340.0,
				clampf(center.y + _rng.randf_range(-90.0, 90.0), bounds.position.y + 30.0, bounds.position.y + bounds.size.y - 30.0)
			)
			positions.append(_ensure_safe_encirclement_point(boss_pos, center, bounds, 260.0))
			continue

		var slot_idx := slot_order[i % slot_order.size()]
		var ang := base_ang + (TAU * float(slot_idx) / float(maxi(1, count))) + _rng.randf_range(-0.22, 0.22)
		var ring_dist := _rng.randf_range(330.0, 445.0) if arch == "ranged_shooter" else _rng.randf_range(245.0, 340.0)
		var candidate := center + Vector2.RIGHT.rotated(ang) * ring_dist
		positions.append(_ensure_safe_encirclement_point(candidate, center, bounds, 215.0))

	return positions


func _ensure_safe_encirclement_point(candidate: Vector2, focus: Vector2, bounds: Rect2, min_dist: float) -> Vector2:
	var clamped := Vector2(
		clampf(candidate.x, bounds.position.x, bounds.position.x + bounds.size.x),
		clampf(candidate.y, bounds.position.y, bounds.position.y + bounds.size.y)
	)
	if clamped.distance_to(focus) >= min_dist:
		return clamped

	# Reflect into open space toward the arena center when wall-clamping gets too close
	var arena_center := bounds.get_center()
	var away := VectorUtils.safe_direction(focus, arena_center, Vector2.RIGHT).rotated(_rng.randf_range(-0.85, 0.85))
	var fallback := focus + away * (min_dist + 45.0)
	return Vector2(
		clampf(fallback.x, bounds.position.x, bounds.position.x + bounds.size.x),
		clampf(fallback.y, bounds.position.y, bounds.position.y + bounds.size.y)
	)


func spawn_wave(specs: Array[Dictionary], area_index: int) -> void:
	_spawn_generation += 1
	var gen := _spawn_generation
	var positions := compute_encirclement_spawn_positions(specs)
	var has_boss := false
	for spec in specs:
		if bool(spec.get("is_boss", false)):
			has_boss = true
			break

	if not is_inside_tree() or specs.size() <= 1 or has_boss:
		_pending_spawns = 0
		for i in range(specs.size()):
			var spec := specs[i]
			var arch := str(spec.get("archetype", "melee_hunter"))
			var is_boss := bool(spec.get("is_boss", false))
			spawn_enemy(arch, positions[i], area_index, is_boss)
		return

	# Staggered cinematic convergence from multiple perimeter bearings
	_pending_spawns = specs.size()
	for i in range(specs.size()):
		var spec := specs[i]
		var arch := str(spec.get("archetype", "melee_hunter"))
		var pos := positions[i]
		var delay := float(i) * 0.11
		if delay <= 0.01:
			_pending_spawns = maxi(0, _pending_spawns - 1)
			spawn_enemy(arch, pos, area_index, false)
			GameEvents.emit_vfx("teleport", pos, {"phase": "arrive", "shockwave": false})
		else:
			get_tree().create_timer(delay, false).timeout.connect(func() -> void:
				if gen != _spawn_generation:
					return
				_pending_spawns = maxi(0, _pending_spawns - 1)
				spawn_enemy(arch, pos, area_index, false)
				GameEvents.emit_vfx("teleport", pos, {"phase": "arrive", "shockwave": false})
			)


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
		GameEvents.boss_spawned.emit(enemy, "Malakor, The Severed Regent")
	return enemy


func spawn_boss_minion(archetype: String, near_pos: Vector2, area_index: int) -> EnemyBase:
	if not ARCHETYPE_SCENES.has(archetype):
		return null
	var pos := near_pos + Vector2(randf_range(-130.0, 130.0), randf_range(-110.0, 110.0))
	pos = VectorUtils.clamp_to_rect(pos, GameConfig.ARENA_RECT, 42.0)
	var enemy := spawn_enemy(archetype, pos, area_index, false)
	if enemy != null:
		enemy.is_boss_summon = true
		var hp_mult := balance.boss_summon_hp_scale if balance != null else 0.45
		enemy.max_health = maxf(25.0, enemy.max_health * hp_mult)
		enemy.current_health = enemy.max_health
		GameEvents.emit_vfx("teleport", pos, {"phase": "arrive", "shockwave": false})
	return enemy


func get_boss_summon_count() -> int:
	var count := 0
	for e in get_active_enemies():
		if e is EnemyBase and (e as EnemyBase).is_boss_summon:
			count += 1
	return count


func get_active_enemies() -> Array:
	var valid: Array = []
	for e in _active:
		if e != null and is_instance_valid(e) and not e.is_dead():
			valid.append(e)
	return valid


func clear_all() -> void:
	_spawn_generation += 1
	_pending_spawns = 0
	for e in _active:
		if e != null and is_instance_valid(e):
			e.queue_free()
	_active.clear()


func _on_enemy_died(enemy: EnemyBase, world_pos: Vector2) -> void:
	_active.erase(enemy)
	if enemy.is_boss:
		# Dissolve lingering boss summons so slaying Malakor immediately wins cleanly
		for leftover in get_active_enemies():
			if leftover is EnemyBase and (leftover as EnemyBase).is_boss_summon:
				(leftover as EnemyBase).take_damage(99999.0, {"source": "boss_banish"})
	if balance != null and pickup_parent != null and _rng.randf() <= balance.heal_drop_chance:
		var orb: HealPickup = HEAL_PICKUP_SCENE.instantiate()
		orb.global_position = world_pos
		orb.heal_amount = balance.heal_pickup_amount
		pickup_parent.call_deferred("add_child", orb)
	if _pending_spawns <= 0 and get_active_enemies().is_empty():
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
