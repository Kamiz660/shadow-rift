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
var facing_dir: Vector2 = Vector2.RIGHT

var _attack_timer: float = 0.0
var _iframe_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _dash_empower_timer: float = 0.0
var _dash_empower_duration: float = 2.5
var _dash_empower_mult: float = 1.0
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
	_is_dead = false
	_attack_timer = 0.0
	_iframe_timer = 0.0
	_hit_flash_timer = 0.0
	_dash_empower_timer = 0.0
	_dash_empower_mult = 1.0
	GameEvents.dash_empower_changed.emit(false, 0.0, 1.0)
	GameEvents.player_healed.emit(current_health, max_health)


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
	if not is_dashing:
		var move_input := Vector2.ZERO
		if _controls_enabled:
			move_input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
		var speed := balance.player_move_speed + (upgrade_manager.move_speed_bonus if upgrade_manager else 0.0)
		velocity = MovementSystem.compute_walk_velocity(move_input, speed)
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
	if projectile_parent == null:
		return
	var atk_speed := upgrade_manager.attack_speed_mult if upgrade_manager else 1.0
	_attack_timer = balance.normal_attack_interval / maxf(0.25, atk_speed)

	var empower_mult := consume_dash_empower()
	var dir := VectorUtils.safe_direction(global_position, aim_pos, facing_dir)
	var proj: Projectile = PROJECTILE_SCENE.instantiate()
	proj.global_position = global_position + dir * 18.0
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
		"color": Color("#fef08a") if empower_mult > 1.01 else Color("#e2e8f0"),
		"trail_color": Color("#a855f7") if empower_mult > 1.01 else Color("#38bdf8"),
	})
	GameEvents.player_shot_fired.emit("normal")
	GameEvents.emit_sfx("attack_throw", 0.09)
	if _visuals != null:
		_visuals.trigger_attack_squash()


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
