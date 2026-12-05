class_name Player
extends CharacterBody2D

## Shadow Assassin player controller.
## Coordinates input, movement, aiming, normal attack, AbilityManager, HP,
## and the supernatural rebirth materialization sequence (non-blocking movement).

const PROJECTILE_SCENE := preload("res://scenes/entities/Projectile.tscn")

var balance: BalanceConfig
var upgrade_manager: UpgradeManager
var ability_manager: AbilityManager
var projectile_parent: Node = null
var enemy_provider: Callable

var max_health: float = 100.0
var current_health: float = 100.0
var max_ammo: int = 6
var ammo: int = 6
var facing_dir: Vector2 = Vector2.RIGHT

var _attack_timer: float = 0.0
var _iframe_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _dash_empower_timer: float = 0.0
var _dash_empower_duration: float = 2.5
var _dash_empower_mult: float = 1.0
var _impulse_vel: Vector2 = Vector2.ZERO
var _impulse_timer: float = 0.0
var _impulse_duration: float = 0.1
var _is_dead: bool = false
var _controls_enabled: bool = true

@onready var _visuals: PlayerVisuals = $Visuals


func _ready() -> void:
	add_to_group("player")
	collision_layer = 1 << 1 # Layer 2: player
	collision_mask = 1       # Layer 1: arena_bounds (no collision with enemies!)


func initialize(
	p_balance: BalanceConfig,
	p_upgrades: UpgradeManager,
	p_ability_mgr: AbilityManager,
	p_enemy_provider: Callable,
	p_proj_parent: Node
) -> void:
	balance = p_balance
	upgrade_manager = p_upgrades
	ability_manager = p_ability_mgr
	enemy_provider = p_enemy_provider
	projectile_parent = p_proj_parent

	max_health = balance.player_max_health + (upgrade_manager.max_health_bonus if upgrade_manager else 0.0)
	current_health = max_health
	max_ammo = maxi(1, balance.rifle_max_ammo)
	ammo = max_ammo
	_is_dead = false
	_attack_timer = 0.0
	_iframe_timer = 0.0
	_hit_flash_timer = 0.0
	_dash_empower_timer = 0.0
	_dash_empower_mult = 1.0
	_impulse_vel = Vector2.ZERO
	_impulse_timer = 0.0
	GameEvents.dash_empower_changed.emit(false, 0.0, 1.0)
	GameEvents.ammo_changed.emit(ammo, max_ammo)
	GameEvents.player_healed.emit(current_health, max_health)


func add_ammo(amount: int) -> void:
	if amount <= 0:
		return
	var prev := ammo
	ammo = clampi(ammo + amount, 0, max_ammo)
	if ammo != prev and not Engine.is_editor_hint():
		GameEvents.ammo_changed.emit(ammo, max_ammo)


func refill_ammo_full() -> void:
	ammo = max_ammo
	if not Engine.is_editor_hint():
		GameEvents.ammo_changed.emit(ammo, max_ammo)


func apply_impulse(vel: Vector2, duration: float) -> void:
	_impulse_vel = vel
	_impulse_duration = maxf(0.02, duration)
	_impulse_timer = _impulse_duration


func play_rebirth() -> void:
	var dur := balance.rebirth_duration if balance else 1.35
	if _visuals != null:
		_visuals.play_rebirth(dur)
	GameEvents.emit_sfx("rebirth", 0.03)
	GameEvents.emit_shake(4.0, 0.2)


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if not enabled:
		velocity = Vector2.ZERO


func refresh_max_health(heal_bonus: float = 0.0) -> void:
	if balance == null:
		return
	var new_max := maxf(20.0, balance.player_max_health + (upgrade_manager.max_health_bonus if upgrade_manager else 0.0))
	var delta_max := new_max - max_health
	max_health = new_max
	if delta_max > 0.0:
		current_health += delta_max
	if heal_bonus > 0.0:
		current_health += heal_bonus
	current_health = clampf(current_health, 0.0, max_health)
	GameEvents.player_healed.emit(current_health, max_health)


func _physics_process(delta: float) -> void:
	if _is_dead or balance == null:
		return

	_attack_timer = maxf(0.0, _attack_timer - delta)
	_iframe_timer = maxf(0.0, _iframe_timer - delta)
	_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
	if _dash_empower_timer > 0.0:
		_dash_empower_timer = maxf(0.0, _dash_empower_timer - delta)
		GameEvents.dash_empower_changed.emit(_dash_empower_timer > 0.0, _dash_empower_timer, _dash_empower_duration)
		if _dash_empower_timer <= 0.0:
			_dash_empower_mult = 1.0

	if ability_manager != null:
		ability_manager.tick(delta)

	var aim_pos := get_global_mouse_position()
	facing_dir = VectorUtils.safe_direction(global_position, aim_pos, facing_dir)

	var is_dashing := ability_manager != null and ability_manager.shadow_dash.is_dashing
	var is_storm := ability_manager != null and ability_manager.blade_storm.is_active
	if _impulse_timer > 0.0:
		_impulse_timer = maxf(0.0, _impulse_timer - delta)
		if _impulse_timer <= 0.0:
			_impulse_vel = Vector2.ZERO

	if not is_dashing:
		var move_input := Vector2.ZERO
		if _controls_enabled:
			move_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var speed := balance.player_move_speed + (upgrade_manager.move_speed_bonus if upgrade_manager else 0.0)
		var walk_vel := MovementSystem.compute_walk_velocity(move_input, speed)
		var imp_factor := (_impulse_timer / maxf(0.01, _impulse_duration)) if _impulse_timer > 0.0 else 0.0
		velocity = walk_vel + _impulse_vel * imp_factor
		move_and_slide()
		MovementSystem.clamp_body_to_arena(self)

	if _controls_enabled:
		_handle_combat_inputs(aim_pos)

	if _visuals != null:
		_visuals.set_visual_state(
			facing_dir,
			velocity,
			is_dashing,
			is_storm,
			_hit_flash_timer > 0.0,
			balance.normal_stab_range,
			_dash_empower_timer > 0.0
		)


func _handle_combat_inputs(aim_pos: Vector2) -> void:
	if Input.is_action_pressed("attack") and _attack_timer <= 0.0:
		_fire_normal_attack(aim_pos)

	if Input.is_action_just_pressed("skill_1") and ability_manager != null:
		ability_manager.try_cast_skill_1(aim_pos)
	if Input.is_action_just_pressed("skill_2") and ability_manager != null:
		ability_manager.try_cast_skill_2(aim_pos)
	if Input.is_action_just_pressed("skill_3") and ability_manager != null:
		ability_manager.try_cast_skill_3(aim_pos)
	if Input.is_action_just_pressed("ult") and ability_manager != null:
		ability_manager.try_cast_ult(aim_pos)


func _fire_normal_attack(aim_pos: Vector2) -> void:
	var atk_speed := upgrade_manager.attack_speed_mult if upgrade_manager else 1.0
	_attack_timer = balance.normal_attack_interval / maxf(0.25, atk_speed)
	var dir := VectorUtils.safe_direction(global_position, aim_pos, facing_dir)

	var enemies: Array = enemy_provider.call() if enemy_provider.is_valid() else []
	var nearby := CollisionSystem.find_enemies_in_radius(enemies, global_position, balance.melee_slash_range)
	if not nearby.is_empty() or ammo <= 0:
		_perform_melee_slash(dir, enemies)
		return

	if projectile_parent == null:
		return
	ammo = maxi(0, ammo - 1)
	GameEvents.ammo_changed.emit(ammo, max_ammo)

	var empower_mult := consume_dash_empower()
	var proj: Projectile = PROJECTILE_SCENE.instantiate()
	proj.global_position = global_position + dir * 24.0
	projectile_parent.add_child(proj)
	proj.configure({
		"direction": dir,
		"speed": balance.normal_projectile_speed,
		"max_range": balance.normal_projectile_range,
		"is_player": true,
		"pierce": false,
		"kind": "normal",
		"attacker": self,
		"balance": balance,
		"mark_system": ability_manager.mark_system if ability_manager else null,
		"upgrade_manager": upgrade_manager,
		"dash_empower_mult": empower_mult,
		"color": Color("#fde047") if empower_mult > 1.01 else Color("#f8fafc"),
		"trail_color": Color("#a855f7") if empower_mult > 1.01 else Color("#38bdf8"),
	})
	GameEvents.player_shot_fired.emit("normal")
	GameEvents.emit_sfx("attack_throw", 0.08)
	GameEvents.emit_shake(2.2, 0.06)
	apply_impulse(-dir * balance.rifle_recoil_kick, 0.085)
	if _visuals != null:
		_visuals.trigger_rifle_recoil()


func _perform_melee_slash(dir: Vector2, enemies: Array) -> void:
	var empower_mult := consume_dash_empower()
	var dmg_mult := upgrade_manager.damage_mult if upgrade_manager else 1.0
	var bs_bonus := upgrade_manager.backstab_bonus_mult if upgrade_manager else 1.0
	var any_hit := false
	var any_backstab := false
	var hit_count := 0

	for enemy in enemies:
		if enemy == null or not is_instance_valid(enemy) or not (enemy is Node2D):
			continue
		if enemy.has_method("is_dead") and enemy.is_dead():
			continue
		var enemy_pos := (enemy as Node2D).global_position
		var hurt_r := float(enemy.get_hurt_radius()) if enemy.has_method("get_hurt_radius") else 18.0
		if not CollisionSystem.is_target_in_cone(global_position, dir, balance.melee_slash_range, balance.melee_slash_arc_deg, enemy_pos, hurt_r):
			continue
		var enemy_facing: Vector2 = enemy.facing_dir if "facing_dir" in enemy else Vector2.RIGHT
		var hit_info := DamageSystem.compute_normal_attack(
			balance,
			global_position,
			enemy_pos,
			enemy_facing,
			dmg_mult,
			bs_bonus,
			empower_mult
		)
		var is_bs := bool(hit_info["is_backstab"])
		DamageSystem.apply_hit(enemy, float(hit_info["amount"]), {
			"source": "melee_slash",
			"is_stab": true,
			"is_backstab": is_bs,
			"is_empowered": empower_mult > 1.01,
			"hit_pos": enemy_pos,
			"attacker_pos": global_position,
		})
		any_hit = true
		hit_count += 1
		if is_bs:
			any_backstab = true
		GameEvents.emit_vfx("backstab_crit" if is_bs else "hit", enemy_pos, {"dir": dir, "kind": "stab"})

	if hit_count > 0:
		add_ammo(hit_count * balance.rifle_reload_per_melee_hit)
		GameEvents.emit_sfx("backstab_crit" if any_backstab else "stab_hit", 0.06)
		GameEvents.emit_shake(5.0 if any_backstab else 3.2, 0.11)
	else:
		GameEvents.emit_sfx("attack_throw", 0.14)

	GameEvents.player_shot_fired.emit("melee")
	if any_hit:
		GameEvents.player_shot_landed.emit("melee")

	GameEvents.emit_vfx("melee_slash", global_position, {
		"dir": dir,
		"radius": balance.melee_slash_range,
		"arc_deg": balance.melee_slash_arc_deg,
		"crit": any_backstab,
		"empowered": empower_mult > 1.01,
	})
	apply_impulse(dir * 105.0, 0.09)
	if _visuals != null:
		_visuals.trigger_melee_swing()


func grant_dash_empower(duration: float, mult: float) -> void:
	_dash_empower_duration = maxf(0.1, duration)
	_dash_empower_timer = _dash_empower_duration
	_dash_empower_mult = maxf(1.0, mult)
	GameEvents.dash_empower_changed.emit(true, _dash_empower_timer, _dash_empower_duration)
	GameEvents.emit_sfx("dash_empower", 0.04)


func consume_dash_empower() -> float:
	if _dash_empower_timer <= 0.0:
		return 1.0
	var mult := _dash_empower_mult
	_dash_empower_timer = 0.0
	_dash_empower_mult = 1.0
	GameEvents.dash_empower_changed.emit(false, 0.0, _dash_empower_duration)
	return mult


func trigger_spin_slash() -> void:
	if _visuals != null:
		_visuals.trigger_spin_slash()


func face_towards(target_pos: Vector2) -> void:
	facing_dir = VectorUtils.safe_direction(global_position, target_pos, facing_dir)


func grant_invulnerability(duration: float) -> void:
	_iframe_timer = maxf(_iframe_timer, duration)


func is_invulnerable() -> bool:
	return _iframe_timer > 0.0 or _is_dead


func is_dead() -> bool:
	return _is_dead


func take_damage(amount: float, _meta: Dictionary = {}) -> float:
	if is_invulnerable():
		return 0.0
	var dealt := minf(current_health, maxf(0.0, amount))
	current_health = maxf(0.0, current_health - dealt)
	_hit_flash_timer = 0.14
	_iframe_timer = 0.25
	GameEvents.player_damaged.emit(current_health, max_health)
	GameEvents.emit_sfx("player_hurt")
	GameEvents.emit_shake(6.5, 0.18)
	if current_health <= 0.0:
		_is_dead = true
		velocity = Vector2.ZERO
		GameEvents.player_died.emit()
	return dealt


func heal(amount: float) -> void:
	if _is_dead or amount <= 0.0:
		return
	current_health = minf(max_health, current_health + amount)
	GameEvents.player_healed.emit(current_health, max_health)
