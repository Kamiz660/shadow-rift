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
	var cfg := ResourceLoader.load("res://resources/balance/default_balance.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as BalanceConfig
	assert_true(cfg != null, "default_balance.tres must load cleanly")
	assert_eq(cfg.rifle_max_ammo, 6, "Rifle magazine must hold 6 bullets")
	assert_true(cfg.normal_attack_interval >= 0.4, "Basic attack interval should prevent spam dominance")
	assert_gt(cfg.rift_dagger_speed, cfg.normal_projectile_speed, "Initial Q launch should outpace Rifle tracer before decelerating")
	assert_gt(cfg.hunter_dagger_speed, cfg.normal_projectile_speed, "E Hunter Dart should stay snappier than basic shots")
	assert_gt(cfg.mark_pop_burst_damage, cfg.normal_attack_damage * 2.0, "Mark pop combo should reward ability chains")
	assert_true(cfg.melee_hunter_speed > cfg.ranged_shooter_speed, "Melee hunters should move faster than ranged archers")
	assert_true(cfg.sniper_lock_duration >= 0.35 and cfg.sniper_bolt_speed >= 800.0, "Archer sniper must lock briefly before firing a fast bolt")
	assert_true(cfg.rift_spin_radius <= 95.0, "Q collection AoE should stay tuned tighter")
	assert_true(cfg.rift_dagger_cooldown < cfg.dash_cooldown, "Q Rift Blade should have faster CD than Shadow Dash")
	assert_true(GameConfig.ARENA_RECT.end.y <= 550.0, "Bottom HUD must sit cleanly below arena bounds")


func test_dash_empower_and_backstab_stacking() -> void:
	var bal := _make_balance()
	var target_pos := Vector2(400, 300)
	var target_facing := Vector2.RIGHT
	# Base far = 20, Backstab = 50; with 2.4x Dash Empower = 48 (far) and 120 (backstab)
	var far_emp := DamageSystem.compute_normal_attack(bal, Vector2(100, 300), target_pos, target_facing, 1.0, 1.0, 2.4)
	assert_true(far_emp["is_empowered"], "Flag should reflect Dash Empower multiplier > 1")
	assert_eq(far_emp["amount"], 48.0)
	var bs_emp := DamageSystem.compute_normal_attack(bal, Vector2(310, 300), target_pos, target_facing, 1.0, 1.0, 2.4)
	assert_true(bs_emp["is_backstab"])
	assert_eq(bs_emp["amount"], 120.0)


func test_void_cleaver_cone_hit_detection() -> void:
	var origin := Vector2(400, 300)
	var facing := Vector2.RIGHT
	assert_true(CollisionSystem.is_target_in_cone(origin, facing, 165.0, 128.0, Vector2(520, 300), 14.0), "Direct front target must be hit by Cleaver cone")
	assert_true(CollisionSystem.is_target_in_cone(origin, facing, 165.0, 128.0, Vector2(490, 380), 14.0), "Within 64-deg half angle must be hit")
	assert_false(CollisionSystem.is_target_in_cone(origin, facing, 165.0, 128.0, Vector2(310, 300), 14.0), "Behind Cleaver must remain safe for Backstabs")
	assert_false(CollisionSystem.is_target_in_cone(origin, facing, 165.0, 128.0, Vector2(610, 300), 14.0), "Out of range target must remain safe")


func test_rift_dagger_blink_spins_without_marking() -> void:
	var bal := _make_balance()
	var ms := MarkSystem.new()
	var cds := CooldownSystem.new()
	var upg := UpgradeManager.new()
	var p := Node2D.new()
	var enemy := EnemyBase.new()
	enemy.global_position = Vector2(520, 300)
	enemy.current_health = 100.0
	enemy.max_health = 100.0
	track(p)
	track(enemy)

	var rift := RiftDagger.new()
	track(rift)
	var dagger := RiftDaggerObject.new()
	dagger.global_position = Vector2(500, 300)
	dagger.stuck_enemy = enemy
	track(dagger)

	var provider := func() -> Array: return [enemy]
	rift.setup(bal, p, cds, ms, upg, provider, null)
	rift.active_dagger = dagger
	rift._execute_blink()

	assert_false(ms.is_marked(enemy), "Q Rift Dagger retrieval spin MUST NOT mark enemies")
	assert_true(enemy.current_health < 100.0, "Q Rift Dagger arrival spin must deal surrounding damage")


func test_rift_blade_walk_pickup_and_rifle_ammo() -> void:
	var bal := _make_balance()
	var ms := MarkSystem.new()
	var cds := CooldownSystem.new()
	var upg := UpgradeManager.new()
	var p := Node2D.new()
	p.global_position = Vector2(510, 300)
	track(p)

	var rift := RiftDagger.new()
	track(rift)
	var blade := RiftDaggerObject.new()
	blade.global_position = Vector2(500, 300)
	blade.state = RiftDaggerObject.State.STUCK_GROUND
	blade._aoe_radius = bal.rift_spin_radius
	blade._pickup_arm_delay = 0.0
	blade._stick_remaining = 3.0
	track(blade)

	rift.setup(bal, p, cds, ms, upg, func() -> Array: return [], null)
	rift.active_dagger = blade
	rift.tick(0.016)
	assert_eq(rift.active_dagger, null, "Walking into dropped Q blade AoE zone must collect it")
	assert_true(cds.get_remaining("skill_1") < bal.rift_dagger_cooldown * 0.65, "Walk-over collection must refund 40% cooldown")

	var player := Player.new()
	player.max_ammo = 6
	player.ammo = 2
	track(player)
	player.add_ammo(3)
	assert_eq(player.ammo, 5, "Dash/melee ammo refill adds cleanly")
	player.add_ammo(4)
	assert_eq(player.ammo, 6, "Ammo must cap cleanly at 6")


func test_run_metrics_accuracy_peak_dps_and_threat_skulls() -> void:
	var m := RunMetrics.new()
	m.record_shot_fired()
	m.record_shot_fired()
	m.record_shot_fired()
	m.record_shot_fired()
	m.record_shot_landed()
	m.record_shot_landed()
	m.record_shot_landed()
	assert_eq(m.get_accuracy_percent(), 75.0)

	m.tick(1.0)
	m.record_damage_dealt(120.0, true)
	m.tick(0.5)
	m.record_damage_dealt(80.0, false)
	# 200 dmg in 2.0s rolling window = 100.0 Peak DPS
	assert_eq(m.highest_dps, 100.0)
	m.tick(2.5)
	m.record_damage_dealt(20.0, false)
	assert_eq(m.highest_dps, 100.0, "Peak DPS must retain highest 2s burst window")

	for _i in range(6):
		m.record_dash_reset()
	m.record_damage_taken(35.0)
	assert_eq(m.compute_threat_skulls(true), 5, "Fast, accurate, high-reset Victory run should achieve 5-skull Apex threat")
	assert_true(m.compute_threat_skulls(false) <= 3, "Defeat threat skulls must cap at 3")

	var apex_pal := ResultsViewBuilder.get_threat_palette(5, true)
	var apex_accent: Color = apex_pal["accent"]
	assert_true(bool(apex_pal.get("is_highest", false)), "Rank 5 skull tier must mark is_highest")
	assert_true(apex_accent.b >= 0.95 and apex_accent.g >= 0.8 and apex_accent.r <= 0.1, "Highest threat skulls (5/5) must be cyber blue")

	var logo := ArcadeTitleLogo.new()
	track(logo)
	logo._ready()
	var bounds := logo.get_title_bounds()
	assert_true(bounds.x >= 500.0 and bounds.y >= 60.0 and logo.italic_tan > 0.1, "Italic Krillion-inspired ArcadeTitleLogo must compute wide display bounds")

	var skull_logo := MenuSkullLogo.new()
	track(skull_logo)
	skull_logo._ready()
	skull_logo.trigger_glitch(0.22)
	assert_true(skull_logo._glitch.is_glitching(), "Bottom-left MenuSkullLogo must trigger two-layer glitch cleanly")

	var btn := CyberGlitchButton.new()
	track(btn)
	btn.size = Vector2(280, 44)
	btn._ready()
	btn._on_hover_trigger()
	assert_true(btn._glitch.is_glitching(), "CyberGlitchButton hover must trigger pixel-slice & dash burst")


func test_pause_process_mode_hierarchy() -> void:
	var main_packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	assert_true(main_packed != null, "main.tscn must load cleanly")
	var inst := main_packed.instantiate()
	track(inst)
	assert_eq(inst.get_node("Arena").process_mode, Node.PROCESS_MODE_PAUSABLE, "Arena must pause on Esc/Boss")
	assert_eq(inst.get_node("WaveManager").process_mode, Node.PROCESS_MODE_PAUSABLE, "WaveManager must pause on Esc/Boss")
	assert_eq(inst.get_node("RunManager").process_mode, Node.PROCESS_MODE_PAUSABLE, "RunManager must pause on Esc/Boss")
	assert_eq(inst.get_node("PauseMenu").process_mode, Node.PROCESS_MODE_ALWAYS, "PauseMenu must stay responsive while paused")
	assert_eq(inst.get_node("BossIntroOverlay").process_mode, Node.PROCESS_MODE_ALWAYS, "BossIntroOverlay must animate while paused")
	assert_eq(inst.get_node("VictoryScreen").process_mode, Node.PROCESS_MODE_ALWAYS, "VictoryScreen must stay responsive while paused")
