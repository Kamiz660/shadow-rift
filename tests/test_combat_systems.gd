@tool
extends McpTestSuite


func suite_name() -> String:
	return "combat_systems"


func _make_balance() -> BalanceConfig:
	var b := BalanceConfig.new()
	b.normal_attack_damage = 20.0
	b.normal_stab_range = 160.0
	b.normal_stab_multiplier = 1.25
	b.backstab_multiplier = 2.5
	b.backstab_cone_angle_deg = 120.0
	b.dash_base_damage = 10.0
	b.dash_cooldown = 6.5
	b.mark_pop_burst_damage = 40.0
	b.mark_pop_cooldown_reduction = 1.5
	b.mark_pop_ult_charge = 15.0
	b.ult_charge_per_hit = 3.0
	return b


func test_normal_attack_ranged_vs_stab_vs_backstab() -> void:
	var bal := _make_balance()
	var target_pos := Vector2(400, 300)
	var target_facing := Vector2.RIGHT

	# Far ranged shot (outside stab range) -> base damage
	var far_res := DamageSystem.compute_normal_attack(bal, Vector2(100, 300), target_pos, target_facing)
	assert_false(far_res["is_stab"], "Far shot should not be a stab")
	assert_false(far_res["is_backstab"], "Far shot should not be a backstab")
	assert_eq(far_res["amount"], 20.0)

	# Close frontal hit (within stab range, facing player) -> stab only
	var front_res := DamageSystem.compute_normal_attack(bal, Vector2(500, 300), target_pos, target_facing)
	assert_true(front_res["is_stab"], "Close frontal hit should be a stab")
	assert_false(front_res["is_backstab"], "Close frontal hit should not be a backstab")
	assert_eq(front_res["amount"], 25.0)

	# Close hit from behind enemy facing -> backstab!
	var back_res := DamageSystem.compute_normal_attack(bal, Vector2(310, 300), target_pos, target_facing)
	assert_true(back_res["is_stab"], "Close rear hit should be a stab")
	assert_true(back_res["is_backstab"], "Close rear hit should trigger backstab")
	assert_eq(back_res["amount"], 50.0)


func test_mark_system_lifecycle_and_expiration() -> void:
	var ms := MarkSystem.new()
	var dummy := Node2D.new()
	track(dummy)

	ms.apply_mark(dummy, 2.0, "hunter")
	assert_true(ms.is_marked(dummy))
	assert_eq(ms.active_count(), 1)

	ms.tick(1.2)
	assert_true(ms.is_marked(dummy), "Mark should still be active at 0.8s remaining")

	ms.tick(1.0)
	assert_false(ms.is_marked(dummy), "Mark should expire once duration elapses")
	assert_eq(ms.active_count(), 0)


func test_cooldown_system_multi_charge_and_free_cast() -> void:
	var cds := CooldownSystem.new()
	cds.register_skill("skill_2", 4.0, 2)
	cds.register_skill("skill_3", 6.5, 1)

	assert_eq(cds.get_charges("skill_2"), 2)
	cds.consume("skill_2")
	assert_eq(cds.get_charges("skill_2"), 1)
	assert_true(cds.can_cast("skill_2"), "Second charge should remain castable")
	cds.consume("skill_2")
	assert_eq(cds.get_charges("skill_2"), 0)
	assert_false(cds.can_cast("skill_2"))

	cds.tick(4.0)
	assert_eq(cds.get_charges("skill_2"), 1)

	# Blade Storm unlimited dash override
	cds.consume("skill_3")
	assert_false(cds.can_cast("skill_3"))
	cds.set_free_cast("skill_3", true)
	assert_true(cds.can_cast("skill_3"), "Free-cast override should allow unlimited dashes")
	cds.consume("skill_3")
	assert_true(cds.can_cast("skill_3"))


func test_dash_through_marked_enemy_pops_mark_and_resets_dash_cd() -> void:
	var bal := _make_balance()
	var ms := MarkSystem.new()
	var cds := CooldownSystem.new()
	cds.register_skill("skill_1", 4.5, 1)
	cds.register_skill("skill_2", 4.0, 2)
	cds.register_skill("skill_3", 6.5, 1)

	var enemy := Node2D.new()
	track(enemy)

	# Put skill_1 and skill_3 on cooldown, then mark enemy and dash through
	cds.consume("skill_1")
	cds.consume("skill_3")
	assert_false(cds.can_cast("skill_3"))

	ms.apply_mark(enemy, 5.0, "rift")
	var result := DamageSystem.resolve_dash_pass_through(enemy, bal, ms, cds)

	assert_true(result["mark_popped"], "Passing through marked enemy must pop mark")
	assert_true(result["dash_reset"], "Popping mark with dash must reset dash cooldown")
	assert_false(ms.is_marked(enemy), "Mark must be consumed after pop")
	assert_true(cds.can_cast("skill_3"), "Dash cooldown should be reset to castable")
	assert_eq(result["damage"], 50.0)
	assert_eq(cds.get_remaining("skill_1"), 3.0)


func test_central_balance_pacing_and_hud_clearance() -> void:
	var cfg := ResourceLoader.load("res://resources/balance/default_balance.tres") as BalanceConfig
	assert_true(cfg != null, "default_balance.tres must load cleanly")
	# Deliberate pacing invariants: abilities stay faster & higher-impact than basic spam
	assert_true(cfg.normal_attack_interval >= 0.4, "Basic attack interval should prevent spam dominance")
	assert_gt(cfg.rift_dagger_speed, cfg.normal_projectile_speed, "Rift Dagger should stay snappier than basic throws")
	assert_gt(cfg.hunter_dagger_speed, cfg.normal_projectile_speed, "Hunter Dagger should stay snappier than basic throws")
	assert_gt(cfg.mark_pop_burst_damage, cfg.normal_attack_damage * 2.0, "Mark pop combo should reward ability chains")
	assert_true(cfg.ranged_shooter_projectile_speed < 340.0, "Enemy projectiles should remain readable/dodgeable")
	assert_true(GameConfig.ARENA_RECT.end.y <= 550.0, "Bottom HUD must sit cleanly below arena bounds")
