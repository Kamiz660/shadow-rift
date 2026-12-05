class_name EnemyBase
extends CharacterBody2D

## Shared enemy body: HP, facing/turn-rate, knockback, and AI/Visuals wiring.
## Intentionally has zero rendering code (delegated to EnemyVisuals) and zero
## passive contact damage (enemies only hurt via telegraphed AI attacks).

signal died(enemy: EnemyBase, world_pos: Vector2)

@export var archetype: String = "melee_hunter"
@export var hurt_radius: float = 18.0

var balance: BalanceConfig = null
var mark_system: MarkSystem = null
var player: Node2D = null
var projectile_parent: Node = null
var area_index: int = 1
var is_boss: bool = false
var is_boss_summon: bool = false
var is_tutorial_dummy: bool = false

var max_health: float = 60.0
var current_health: float = 60.0
var move_speed: float = 200.0
var attack_damage: float = 15.0
var turn_speed: float = 3.5

var facing_dir: Vector2 = Vector2.LEFT
var knockback_vel: Vector2 = Vector2.ZERO
var hit_flash_timer: float = 0.0
var telegraph_data: Dictionary = {}
var visual_jump_height: float = 0.0
var cadence_scale: float = 1.0
var is_stunned: bool = false

var _is_dead: bool = false
var _ai: Node = null
var _visuals: Node2D = null


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 1 << 2 # Layer 3: enemies
	collision_mask = 1 | (1 << 2) # Arena walls + enemy-enemy separation (not player!)
	_ai = get_node_or_null("AI")
	_visuals = get_node_or_null("Visuals")


func initialize(
	p_balance: BalanceConfig,
	p_mark_system: MarkSystem,
	p_player: Node2D,
	p_proj_parent: Node,
	p_area_index: int,
	p_is_boss: bool = false
) -> void:
	balance = p_balance
	mark_system = p_mark_system
	player = p_player
	projectile_parent = p_proj_parent
	area_index = p_area_index
	is_boss = p_is_boss

	var hp_scale := 1.0 + float(maxi(0, area_index - 1)) * balance.enemy_area_hp_scale
	var dmg_scale := 1.0 + float(maxi(0, area_index - 1)) * balance.enemy_area_damage_scale
	cadence_scale = maxf(0.62, 1.0 / (1.0 + float(maxi(0, area_index - 1)) * balance.enemy_area_cadence_scale))
	if not is_boss and area_index >= 4:
		var extra_slow := balance.area45_nonboss_slowdown + (0.16 if area_index >= 5 else 0.0)
		cadence_scale *= extra_slow
	visual_jump_height = 0.0
	is_stunned = false
	telegraph_data.clear()

	match archetype:
		"melee_hunter":
			max_health = balance.melee_hunter_hp * hp_scale
			move_speed = balance.melee_hunter_speed
			attack_damage = balance.melee_hunter_damage * dmg_scale
			turn_speed = balance.melee_hunter_turn_speed
			hurt_radius = 16.0
		"ranged_shooter":
			max_health = balance.ranged_shooter_hp * hp_scale
			move_speed = balance.ranged_shooter_speed
			attack_damage = balance.ranged_shooter_damage * dmg_scale
			turn_speed = balance.ranged_shooter_turn_speed
			hurt_radius = 16.0
		"void_cleaver":
			max_health = balance.void_cleaver_hp * hp_scale
			move_speed = balance.void_cleaver_speed
			attack_damage = balance.void_cleaver_damage * dmg_scale
			turn_speed = balance.void_cleaver_turn_speed
			hurt_radius = 20.0
		"heavy_guardian":
			max_health = balance.heavy_guardian_hp * hp_scale
			move_speed = balance.heavy_guardian_speed
			attack_damage = balance.heavy_guardian_damage * dmg_scale
			turn_speed = balance.heavy_guardian_turn_speed
			hurt_radius = 24.0 if not is_boss else 32.0
			if is_boss:
				max_health *= balance.final_boss_hp_multiplier
				attack_damage *= balance.final_boss_damage_multiplier

	current_health = max_health
	_is_dead = false
	if player != null and is_instance_valid(player):
		facing_dir = VectorUtils.safe_direction(global_position, player.global_position, Vector2.LEFT)
	if _ai != null and _ai.has_method("setup"):
		_ai.setup(self)
	if _visuals != null and _visuals.has_method("setup"):
		_visuals.setup(self)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
	knockback_vel = MovementSystem.decay_knockback(knockback_vel, delta)

	if _ai != null and _ai.has_method("tick_ai") and not is_tutorial_dummy:
		_ai.tick_ai(delta)
	elif is_tutorial_dummy:
		velocity = knockback_vel
		move_and_slide()
		MovementSystem.clamp_body_to_arena(self, 28.0)

	if _visuals != null:
		_visuals.queue_redraw()


func turn_toward(target_dir: Vector2, delta: float, rate_multiplier: float = 1.0) -> void:
	if target_dir.length_squared() < 0.0001:
		return
	var cur_ang := facing_dir.angle()
	var dst_ang := target_dir.angle()
	var next_ang := MathUtils.move_toward_angle(cur_ang, dst_ang, turn_speed * rate_multiplier * delta)
	facing_dir = Vector2.RIGHT.rotated(next_ang)


func get_angle_to_target(target_dir: Vector2) -> float:
	if target_dir.length_squared() < 0.0001 or facing_dir.length_squared() < 0.0001:
		return 0.0
	return absf(facing_dir.angle_to(target_dir.normalized()))


func needs_turn_to_face(target_dir: Vector2, max_deg: float = 55.0) -> bool:
	return get_angle_to_target(target_dir) > deg_to_rad(max_deg)


func compute_attack_windup_duration(base_duration: float, target_dir: Vector2, is_circle: bool = false) -> float:
	## Realistic turning penalty: flanking or teleporting behind an enemy adds
	## noticeable windup delay as it pivots; area cadence never speeds up turning.
	var angle_frac := clampf(get_angle_to_target(target_dir) / PI, 0.0, 1.0)
	var turn_penalty := angle_frac * (0.48 if is_circle else 0.78)
	return maxf(0.15, base_duration * cadence_scale + turn_penalty)


func apply_knockback(impulse: Vector2) -> void:
	var resist := 0.35 if archetype == "heavy_guardian" else (0.55 if archetype == "void_cleaver" else 1.0)
	if is_boss:
		resist = 0.15
	knockback_vel += impulse * resist


func get_hurt_radius() -> float:
	return hurt_radius


func is_dead() -> bool:
	return _is_dead


func compute_directional_damage_multiplier(meta: Dictionary) -> float:
	## Non-boss HeavyGuardian ("Tank") rewards positioning:
	## Front stays at 1.0x, sides/non-melee rear take 1.5x, Melee Backstab jumps to 4.0x,
	## and Wall-Crash stunned exposes all sides to 1.5x minimum.
	if archetype != "heavy_guardian" or is_boss or is_tutorial_dummy:
		return 1.0
	if bool(meta.get("is_backstab", false)):
		var base_bs := balance.backstab_multiplier if balance != null else 3.0
		return 4.0 / maxf(1.0, base_bs)
	if is_stunned:
		return 1.5
	var src_pos: Vector2 = Vector2.ZERO
	if meta.has("attacker_pos"):
		src_pos = meta["attacker_pos"]
	elif player != null and is_instance_valid(player):
		src_pos = player.global_position
	else:
		return 1.0
	var to_src := VectorUtils.safe_direction(global_position, src_pos, facing_dir)
	var f := facing_dir.normalized() if facing_dir.length_squared() > 0.0001 else Vector2.LEFT
	var dot := clampf(f.dot(to_src), -1.0, 1.0)
	# Front +/- 60 deg stays 1.0x; sides and rear take 1.5x
	if dot < 0.50:
		return 1.5
	if not Engine.is_editor_hint() and str(meta.get("source", "")) in ["normal", "melee_slash"]:
		GameEvents.emit_sfx("parry_heavy", 0.05)
	return 1.0


func take_damage(amount: float, meta: Dictionary = {}) -> float:
	if _is_dead:
		return 0.0
	var scaled_amount := maxf(0.0, amount) * compute_directional_damage_multiplier(meta)
	var dealt := minf(current_health, scaled_amount)
	if is_tutorial_dummy:
		hit_flash_timer = 0.14
		current_health = maxf(max_health * 0.35, current_health - dealt)
		return dealt
	current_health = maxf(0.0, current_health - dealt)
	hit_flash_timer = 0.12
	if current_health <= 0.0:
		_die()
	return dealt


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	telegraph_data.clear()
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	velocity = Vector2.ZERO
	knockback_vel = Vector2.ZERO
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs != null:
		cs.set_deferred("disabled", true)
	if mark_system != null:
		mark_system.clear_target(self)
	died.emit(self, global_position)
	GameEvents.enemy_killed.emit(self, global_position)
	GameEvents.emit_vfx("hit", global_position, {"kind": "enemy_hit"})
	if _visuals != null and _visuals.has_method("play_death_dissolve"):
		_visuals.play_death_dissolve(queue_free)
	else:
		queue_free()
