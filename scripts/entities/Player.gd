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
var _rebirth_timer: float = 0.0
var _rebirth_duration: float = 1.35
var _idle_time: float = 0.0
var _is_dead: bool = false
var _controls_enabled: bool = true

@onready var _rebirth_particles: CPUParticles2D = $RebirthParticles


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
	GameEvents.player_healed.emit(current_health, max_health)


func play_rebirth() -> void:
	_rebirth_duration = balance.rebirth_duration if balance else 1.35
	_rebirth_timer = _rebirth_duration
	if _rebirth_particles != null:
		_rebirth_particles.emitting = false
		_rebirth_particles.restart()
		_rebirth_particles.emitting = true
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

	_idle_time += delta
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_iframe_timer = maxf(0.0, _iframe_timer - delta)
	_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
	if _rebirth_timer > 0.0:
		_rebirth_timer = maxf(0.0, _rebirth_timer - delta)

	if ability_manager != null:
		ability_manager.tick(delta)

	var aim_pos := get_global_mouse_position()
	facing_dir = VectorUtils.safe_direction(global_position, aim_pos, facing_dir)

	var is_dashing := ability_manager != null and ability_manager.shadow_dash.is_dashing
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

	queue_redraw()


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

	var dir := VectorUtils.safe_direction(global_position, aim_pos, facing_dir)
	var proj: Projectile = PROJECTILE_SCENE.instantiate()
	proj.global_position = global_position + dir * 16.0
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
		"color": Color("#e2e8f0"),
		"trail_color": Color("#38bdf8"),
	})
	GameEvents.emit_sfx("attack_throw", 0.09)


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


func _draw() -> void:
	var breath := 1.0 + 0.04 * sin(_idle_time * 4.2)
	var is_dashing := ability_manager != null and ability_manager.shadow_dash.is_dashing
	var is_storm := ability_manager != null and ability_manager.blade_storm.is_active

	# Supernatural Rebirth Sequence (non-blocking, dramatic silhouette entrance)
	var rebirth_alpha := 1.0
	if _rebirth_timer > 0.0:
		var p := 1.0 - (_rebirth_timer / maxf(0.01, _rebirth_duration))
		rebirth_alpha = clampf(smoothstep(0.12, 0.85, p), 0.18, 1.0)
		var ring_r := lerpf(58.0, 20.0, p)
		var rot := p * TAU * 1.4
		# Dimensional summoning sigil & shadow rift pillars
		draw_arc(Vector2.ZERO, ring_r, rot, rot + PI * 1.35, 32, Color(0.13, 0.83, 0.93, (1.0 - p * 0.65) * 0.85), 2.5)
		draw_arc(Vector2.ZERO, ring_r * 0.72, -rot * 1.3, -rot * 1.3 + PI * 1.5, 28, Color(0.66, 0.33, 0.97, (1.0 - p * 0.6) * 0.8), 2.0)
		var beam_w := lerpf(36.0, 4.0, p)
		var beam_h := lerpf(95.0, 18.0, p)
		draw_rect(Rect2(Vector2(-beam_w * 0.5, -beam_h), Vector2(beam_w, beam_h + 12.0)), Color(0.18, 0.85, 0.98, (1.0 - p) * 0.32))
		if p > 0.82:
			var burst_p := (p - 0.82) / 0.18
			draw_arc(Vector2.ZERO, lerpf(16.0, 62.0, burst_p), 0.0, TAU, 28, Color(0.55, 0.95, 1.0, (1.0 - burst_p) * 0.85), 3.0)

	# Subtle shadow ground aura
	draw_circle(Vector2(0, 6), 15.0 * breath, Color(0.04, 0.05, 0.09, 0.65))
	if is_storm:
		draw_arc(Vector2.ZERO, 24.0, 0.0, TAU, 24, Color(0.98, 0.75, 0.14, 0.7), 2.0)

	# Assassin silhouette oriented toward cursor
	var ang := facing_dir.angle()
	var cloak := PackedVector2Array([
		Vector2(18.0 * breath, 0.0).rotated(ang),
		Vector2(-10.0, -13.5 * breath).rotated(ang),
		Vector2(-15.0, -5.0).rotated(ang),
		Vector2(-11.0, 0.0).rotated(ang),
		Vector2(-15.0, 5.0).rotated(ang),
		Vector2(-10.0, 13.5 * breath).rotated(ang),
	])

	var body_col := Color("#0f172a")
	if _hit_flash_timer > 0.0:
		body_col = Color("#fda4af")
	elif is_dashing:
		body_col = Color("#38bdf8")
	body_col.a = (0.55 if is_dashing else 1.0) * rebirth_alpha

	var rim_col := Color("#22d3ee") if not is_storm else Color("#fbbf24")
	if _rebirth_timer > 0.0:
		rim_col = Color("#a855f7").lerp(Color("#22d3ee"), 0.5)
	rim_col.a = rebirth_alpha

	draw_colored_polygon(cloak, body_col)
	draw_polyline(cloak + PackedVector2Array([cloak[0]]), rim_col, 2.0)

	# Spectral eyes & forward dagger tip
	var eye_l := Vector2(6.0, -3.5).rotated(ang)
	var eye_r := Vector2(6.0, 3.5).rotated(ang)
	draw_circle(eye_l, 2.0, Color(0.13, 0.93, 1.0, rebirth_alpha))
	draw_circle(eye_r, 2.0, Color(0.13, 0.93, 1.0, rebirth_alpha))
	draw_line(Vector2(10.0, 5.0).rotated(ang), Vector2(22.0, 3.0).rotated(ang), Color(0.9, 0.95, 1.0, rebirth_alpha), 2.2)

	# Optional debug backstab/stab range indicator (toggled in Esc -> Dev Options)
	if GameEvents.show_debug_cones and balance != null:
		draw_arc(Vector2.ZERO, balance.normal_stab_range, 0.0, TAU, 48, Color(0.22, 0.74, 0.97, 0.25), 1.2)
