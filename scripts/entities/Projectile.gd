class_name Projectile
extends Area2D

## Shared projectile for Normal Attack, Hunter Dagger (Skill 2), and Enemy shots.
## Routes all hit detection and damage math through DamageSystem.

var direction: Vector2 = Vector2.RIGHT
var speed: float = 800.0
var max_range: float = 650.0
var is_player: bool = true
var pierce: bool = false
var kind: String = "normal" # "normal" | "hunter" | "enemy" | "enemy_sniper"
var fixed_damage: float = 14.0

var attacker: Node2D = null
var balance: BalanceConfig = null
var mark_system: MarkSystem = null
var upgrade_manager: UpgradeManager = null

var _color: Color = Color("#38bdf8")
var _trail_color: Color = Color("#22d3ee")
var _traveled: float = 0.0
var _spawn_pos: Vector2 = Vector2.ZERO
var _hit_ids: Dictionary = {}
var _trail_points: PackedVector2Array = PackedVector2Array()
var _trail_line: Line2D = null
var _glow_sprite: Sprite2D = null
var _dash_empower_mult: float = 1.0
var _size_scale: float = 1.0
var _landed_shot: bool = false
var _pierce_count: int = 0


func configure(opts: Dictionary) -> void:
	direction = (opts.get("direction", Vector2.RIGHT) as Vector2).normalized()
	speed = float(opts.get("speed", 800.0))
	max_range = float(opts.get("max_range", 650.0))
	is_player = bool(opts.get("is_player", true))
	pierce = bool(opts.get("pierce", false))
	kind = str(opts.get("kind", "normal"))
	fixed_damage = float(opts.get("damage", 14.0))
	attacker = opts.get("attacker", null)
	balance = opts.get("balance", null)
	mark_system = opts.get("mark_system", null)
	upgrade_manager = opts.get("upgrade_manager", null)
	_color = opts.get("color", Color("#38bdf8") if is_player else Color("#fb7185"))
	_trail_color = opts.get("trail_color", Color("#22d3ee") if is_player else Color("#f43f5e"))
	_dash_empower_mult = float(opts.get("dash_empower_mult", 1.0))
	var default_scale := 1.0
	if is_player and kind == "normal":
		default_scale = balance.normal_projectile_size_scale if balance else 1.6
	_size_scale = float(opts.get("size_scale", default_scale))
	_apply_hitbox_radius()
	_spawn_pos = global_position
	rotation = direction.angle()
	_setup_trail_and_glow()

	if is_player:
		collision_layer = 1 << 3 # Layer 4: player_projectiles
		collision_mask = 1 << 2  # Layer 3: enemies
	else:
		collision_layer = 1 << 4 # Layer 5: enemy_projectiles
		collision_mask = 1 << 1  # Layer 2: player


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _apply_hitbox_radius() -> void:
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs != null and cs.shape is CircleShape2D:
		var c := (cs.shape as CircleShape2D).duplicate() as CircleShape2D
		if is_player and kind == "normal":
			c.radius = 7.5
		elif is_player and kind == "hunter":
			c.radius = 9.0
		elif kind == "enemy_sniper":
			c.radius = balance.sniper_bolt_radius if balance else 12.0
		else:
			c.radius = 8.0
		cs.shape = c


func _setup_trail_and_glow() -> void:
	if _trail_line == null:
		var w := 7.4 if kind == "hunter" else (8.5 if kind == "enemy_sniper" else (7.0 if not is_player else 4.2))
		_trail_line = ProceduralTextures.create_tapered_trail(
			w,
			Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.88 if (kind == "enemy_sniper" or kind == "hunter") else 0.72),
			Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.0),
			true
		)
		_trail_line.top_level = true
		_trail_line.z_index = -1
		add_child(_trail_line)
	if _glow_sprite == null:
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_glow_sprite = Sprite2D.new()
		_glow_sprite.texture = ProceduralTextures.get_soft_disc_texture(32)
		_glow_sprite.material = add_mat
		var g_s := 0.72 if kind == "hunter" else (0.78 if kind == "enemy_sniper" else (0.62 if not is_player else (0.62 if _dash_empower_mult > 1.01 else 0.42)))
		_glow_sprite.scale = Vector2(g_s, g_s)
		_glow_sprite.modulate = Color(_trail_color.r, _trail_color.g, _trail_color.b, 0.48)
		add_child(_glow_sprite)


func _physics_process(delta: float) -> void:
	var step := speed * delta
	global_position += direction * step
	_traveled += step

	var updated := PackedVector2Array([global_position])
	var max_pts := 14 if kind == "hunter" else 9
	for i in range(mini(_trail_points.size(), max_pts)):
		updated.append(_trail_points[i])
	_trail_points = updated
	if _trail_line != null:
		_trail_line.points = _trail_points
	queue_redraw()

	if _traveled >= max_range or not GameConfig.ARENA_RECT.grow(20.0).has_point(global_position):
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if body == null or not is_instance_valid(body):
		return
	var bid := body.get_instance_id()
	if _hit_ids.has(bid):
		return
	if body.has_method("is_dead") and body.is_dead():
		return

	if is_player:
		if not body.is_in_group("enemies"):
			return
		_hit_ids[bid] = true
		if not _landed_shot:
			_landed_shot = true
			GameEvents.player_shot_landed.emit(kind)
		_resolve_player_hit(body)
		if not pierce:
			queue_free()
	else:
		if not body.is_in_group("player"):
			return
		if body.has_method("is_invulnerable") and body.is_invulnerable():
			return
		_hit_ids[bid] = true
		DamageSystem.apply_hit(body, fixed_damage, {"source": "enemy_projectile", "hit_pos": global_position})
		GameEvents.emit_vfx("hit", global_position, {"kind": "enemy_hit"})
		queue_free()


func _resolve_player_hit(enemy: Node2D) -> void:
	if balance == null:
		return
	var dmg_mult := upgrade_manager.damage_mult if upgrade_manager else 1.0
	var bs_bonus := upgrade_manager.backstab_bonus_mult if upgrade_manager else 1.0

	if kind == "hunter":
		var was_marked := mark_system != null and mark_system.is_marked(enemy)
		var dmg := DamageSystem.compute_hunter_dagger_damage(balance, was_marked, dmg_mult)
		if mark_system != null:
			mark_system.apply_mark(enemy, balance.mark_duration, "hunter_dagger")
		DamageSystem.apply_hit(enemy, dmg, {
			"source": "hunter_dagger",
			"hit_pos": enemy.global_position,
			"attacker_pos": global_position - direction * 20.0,
		})
		_pierce_count += 1
		# Penetration exit shockwave bursting out the rear of the skewered target
		GameEvents.emit_vfx("hit", enemy.global_position + direction * 22.0, {"kind": "hunter_pierce", "dir": direction})
		GameEvents.emit_sfx("harpoon_pierce_%d" % _pierce_count, 0.04)
		GameEvents.emit_sfx("mark_apply", 0.04)
		GameEvents.emit_shake(3.4, 0.09)
		return

	# Normal Attack projectile dagger: checks close-range Stab + rear-cone Backstab
	var attacker_pos := attacker.global_position if (attacker != null and is_instance_valid(attacker)) else _spawn_pos
	var enemy_facing: Vector2 = enemy.facing_dir if "facing_dir" in enemy else Vector2.RIGHT
	var hit_info := DamageSystem.compute_normal_attack(
		balance,
		attacker_pos,
		enemy.global_position,
		enemy_facing,
		dmg_mult,
		bs_bonus,
		_dash_empower_mult
	)
	var is_bs := bool(hit_info["is_backstab"])
	var is_stab := bool(hit_info["is_stab"])
	var is_emp := bool(hit_info["is_empowered"])
	DamageSystem.apply_hit(enemy, float(hit_info["amount"]), {
		"source": "normal",
		"is_stab": is_stab,
		"is_backstab": is_bs,
		"is_empowered": is_emp,
		"hit_pos": enemy.global_position,
		"attacker_pos": global_position - direction * 20.0,
	})
	if is_bs or is_emp:
		GameEvents.emit_vfx("backstab_crit" if is_bs else "hit", enemy.global_position, {"dir": direction, "kind": "mark_pop" if is_emp else "normal"})
		GameEvents.emit_sfx("backstab_crit" if is_bs else "mark_pop")
		GameEvents.emit_shake(5.0 if is_bs else 4.2, 0.12)
	elif is_stab:
		GameEvents.emit_vfx("hit", enemy.global_position, {"kind": "stab"})
		GameEvents.emit_sfx("stab_hit")
	else:
		GameEvents.emit_vfx("hit", enemy.global_position, {"kind": "normal"})
		GameEvents.emit_sfx("stab_hit", 0.1)


func _draw() -> void:
	if is_player:
		if kind == "hunter":
			# Barbed 64px Cyber-Harpoon / Javelin with wicked reverse barbs, lance spine & supersonic slipstream
			var shaft := PackedVector2Array([
				Vector2(32.0, 0.0),
				Vector2(18.0, -3.6),
				Vector2(-28.0, -2.6),
				Vector2(-33.0, 0.0),
				Vector2(-28.0, 2.6),
				Vector2(18.0, 3.6),
			])
			draw_colored_polygon(shaft, _color)
			# Wicked double-barbed harpoon head
			var barb_head := PackedVector2Array([
				Vector2(33.0, 0.0),
				Vector2(6.0, -10.5),
				Vector2(13.5, -3.0),
				Vector2(13.5, 3.0),
				Vector2(6.0, 10.5),
			])
			draw_colored_polygon(barb_head, Color("#38bdf8"))
			draw_polyline(barb_head + PackedVector2Array([barb_head[0]]), Color.WHITE, 1.4)
			# Swept metallic tail stabilizers
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				var fin := PackedVector2Array([
					Vector2(-15.0, sf * 2.0),
					Vector2(-31.0, sf * 10.0),
					Vector2(-25.0, sf * 2.2),
				])
				draw_colored_polygon(fin, Color("#7dd3fc"))
				draw_polyline(fin + PackedVector2Array([fin[0]]), Color.WHITE, 1.1)
			# Supersonic tip air-cone & blazing plasma spine
			draw_line(Vector2(-29.0, 0.0), Vector2(30.0, 0.0), Color("#ffffff"), 2.1)
			draw_arc(Vector2(20.0, 0.0), 15.0, -0.78, 0.78, 12, Color(0.22, 0.92, 1.0, 0.65), 1.6)
		else:
			# Supersonic High-Action Rifle tracer round
			var rim := Color("#fef08a") if _dash_empower_mult > 1.01 else Color("#38bdf8")
			var slug := PackedVector2Array([
				Vector2(15.0, 0.0),
				Vector2(5.0, -2.8),
				Vector2(-12.0, -2.4),
				Vector2(-14.0, 0.0),
				Vector2(-12.0, 2.4),
				Vector2(5.0, 2.8),
			])
			draw_colored_polygon(slug, _color)
			draw_polyline(slug + PackedVector2Array([slug[0]]), rim, 1.3)
			draw_line(Vector2(-14.0, 0.0), Vector2(12.0, 0.0), Color("#ffffff"), 2.0)
	elif kind == "enemy_sniper":
		# High-velocity wider-hitbox violet-magenta Sniper bolt
		var bolt := PackedVector2Array([
			Vector2(24.0, 0.0),
			Vector2(8.0, -6.5),
			Vector2(-20.0, -4.5),
			Vector2(-14.0, 0.0),
			Vector2(-20.0, 4.5),
			Vector2(8.0, 6.5),
		])
		draw_colored_polygon(bolt, _color)
		draw_polyline(bolt + PackedVector2Array([bolt[0]]), Color("#f5d0fe"), 1.8)
		draw_line(Vector2(-12.0, 0.0), Vector2(20.0, 0.0), Color("#ffffff"), 2.6)
	else:
		# Crisp glowing enemy energy orb (e.g. Malakor Phase 2 orbs)
		draw_circle(Vector2.ZERO, 8.2, Color(_color, 0.32))
		draw_circle(Vector2.ZERO, 6.2, _color)
		draw_circle(Vector2.ZERO, 3.0, Color("#fff1f2"))
		var spin := _traveled * 0.05
		for i in range(4):
			var a := spin + float(i) * (PI * 0.5)
			var pt := Vector2.RIGHT.rotated(a) * 8.0
			draw_circle(pt, 1.5, Color("#fecdd3"))
