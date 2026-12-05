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
	assert_eq(RunMetrics.get_threat_title(5), "APEX")
	assert_eq(RunMetrics.get_threat_title(4), "LETHAL")
	assert_eq(RunMetrics.get_threat_title(3), "EXECUTIONER")
	assert_eq(RunMetrics.get_threat_title(2), "STALKER")
	assert_eq(RunMetrics.get_threat_title(1), "INITIATE")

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
	assert_eq(inst.get_node("TransitionOverlay").process_mode, Node.PROCESS_MODE_PAUSABLE, "TransitionOverlay must pause on Esc so round-start transitions cannot finish while paused")
	assert_eq(inst.get_node("PauseMenu").process_mode, Node.PROCESS_MODE_ALWAYS, "PauseMenu must stay responsive while paused")
	assert_eq(inst.get_node("BossIntroOverlay").process_mode, Node.PROCESS_MODE_ALWAYS, "BossIntroOverlay must animate while paused")
	assert_eq(inst.get_node("VictoryScreen").process_mode, Node.PROCESS_MODE_ALWAYS, "VictoryScreen must stay responsive while paused")
	assert_true((inst.get_node("PauseMenu") as CanvasLayer).layer > (inst.get_node("TransitionOverlay") as CanvasLayer).layer, "PauseMenu must render above TransitionOverlay curtain")


func test_pause_at_round_start_transition_resumes_controls_and_waves() -> void:
	var rm := RunManager.new()
	track(rm)

	var runs := [0]
	rm.state = RunManager.RunState.PAUSED
	rm.resume_state = RunManager.RunState.PLAYING
	rm._pending_transition_done = func() -> void:
		runs[0] += 1

	# While PAUSED, flush must keep pending round-start completion queued
	rm.flush_pending_transition()
	assert_eq(runs[0], 0, "Pending round-start completion must wait while PAUSED")

	# On resume back to PLAYING, flush must execute it once and clear it
	rm.state = rm.resume_state
	rm.flush_pending_transition()
	assert_eq(runs[0], 1, "Resuming from round-start pause must execute deferred area entry")
	rm.flush_pending_transition()
	assert_eq(runs[0], 1, "Deferred callback must run at most once")

	# Cancelling pending transition clears any queued callback and bumps token
	var prev_tid := rm._transition_id
	rm._pending_transition_done = func() -> void:
		runs[0] += 1
	rm.cancel_pending_transition()
	assert_true(rm._transition_id > prev_tid, "cancel_pending_transition must advance token")
	rm.flush_pending_transition()
	assert_eq(runs[0], 1, "Cancelled transition callback must not fire")

	# WaveManager generation increments on stop() so stale timers cannot spawn
	var wm := WaveManager.new()
	track(wm)
	var gen0 := wm._generation
	wm.stop()
	assert_true(wm._generation > gen0 and not wm._running, "WaveManager.stop() must advance generation and clear _running")


func test_void_cleaver_split_jump_and_attack() -> void:
	var bal := BalanceConfig.new()
	var dummy := EnemyBase.new()
	track(dummy)
	dummy.archetype = "void_cleaver"
	dummy.balance = bal
	dummy.move_speed = bal.void_cleaver_speed
	dummy.attack_damage = bal.void_cleaver_damage
	dummy.turn_speed = bal.void_cleaver_turn_speed
	dummy.cadence_scale = 1.0
	dummy.facing_dir = Vector2.RIGHT
	dummy.global_position = Vector2(240.0, 260.0)

	var p := Node2D.new()
	track(p)
	p.global_position = Vector2(560.0, 260.0) # Far outside cleave radius
	dummy.player = p

	var ai := VoidCleaverAI.new()
	track(ai)
	ai.setup(dummy)
	ai._jump_cd = 0.0
	ai._cd_timer = 0.0
	ai.tick_ai(0.016)
	assert_eq(ai.state, VoidCleaverAI.State.GAP_JUMP, "Far player must trigger separate GAP_JUMP")
	ai.tick_ai(0.10)
	assert_true(dummy.telegraph_data.is_empty(), "GAP_JUMP must not render telegraph lines or floor markers")
	assert_gt(dummy.visual_jump_height, 0.0, "GAP_JUMP must animate visual_jump_height smoothly")

	# Finish jump -> settle -> cleave telegraph
	ai.tick_ai(0.25)
	ai.tick_ai(0.15)
	assert_eq(ai.state, VoidCleaverAI.State.TELEGRAPH, "Landing from GAP_JUMP must transition into separate Cleave telegraph")
	assert_eq(str(dummy.telegraph_data.get("type", "")), "arc", "Cleave telegraph must render arc shape")
	assert_false(dummy.telegraph_data.has("origin_offset"), "Cleave telegraph must not show jump tether offset")


func test_boss_variants_and_hp_milestones() -> void:
	var bal := BalanceConfig.new()
	var saved_variant := GameEvents.boss_variant
	for variant_id in [GameConfig.BossVariant.COMBINED_REGENT, GameConfig.BossVariant.APEX_CHIMERA, GameConfig.BossVariant.VOID_EXECUTIONER]:
		GameEvents.boss_variant = variant_id
		var boss := EnemyBase.new()
		track(boss)
		boss.archetype = "heavy_guardian"
		boss.is_boss = true
		boss.balance = bal
		boss.max_health = 1000.0
		boss.current_health = 650.0 # Crosses 70% milestone
		boss.move_speed = bal.heavy_guardian_speed
		boss.attack_damage = bal.heavy_guardian_damage
		boss.turn_speed = bal.heavy_guardian_turn_speed
		boss.facing_dir = Vector2.RIGHT
		boss.global_position = Vector2(300.0, 260.0)

		var p := Node2D.new()
		track(p)
		p.global_position = Vector2(540.0, 260.0)
		boss.player = p

		var ai := HeavyGuardianAI.new()
		track(ai)
		ai.setup(boss)
		ai._cd_timer = 0.0
		ai.tick_ai(0.016)
		assert_true(ai._highest_milestone_triggered >= 1, "Crossing 70% HP must register Boss Milestone 1")
		if variant_id == GameConfig.BossVariant.APEX_CHIMERA:
			assert_eq(ai._active_pattern, HeavyGuardianAI.BossPattern.TRIPLE_SNIPER, "Apex Chimera milestone 1 triggers Triple Sniper")
		else:
			assert_eq(ai._active_pattern, HeavyGuardianAI.BossPattern.VOID_RING, "Regent/Executioner milestone 1 triggers Void Ring")
	GameEvents.boss_variant = saved_variant


func test_encirclement_spawn_positions_surround_player() -> void:
	var mgr := EnemyManager.new()
	track(mgr)
	var p := Node2D.new()
	track(p)
	p.global_position = GameConfig.ARENA_RECT.get_center()
	mgr.player = p

	var specs: Array[Dictionary] = [
		{"archetype": "melee_hunter"},
		{"archetype": "ranged_shooter"},
		{"archetype": "void_cleaver"},
		{"archetype": "heavy_guardian"},
	]
	var pts := mgr.compute_encirclement_spawn_positions(specs)
	assert_eq(pts.size(), 4, "Encirclement must return one spawn per enemy spec")

	var min_x := INF
	var max_x := -INF
	var min_y := INF
	var max_y := -INF
	for pt in pts:
		assert_true(GameConfig.ARENA_RECT.has_point(pt), "Encirclement spawn must stay inside ARENA_RECT")
		assert_true(pt.distance_to(p.global_position) >= 210.0, "Encirclement spawn must keep safe distance from player")
		min_x = minf(min_x, pt.x)
		max_x = maxf(max_x, pt.x)
		min_y = minf(min_y, pt.y)
		max_y = maxf(max_y, pt.y)
	assert_true(min_x < p.global_position.x and max_x > p.global_position.x, "Enemies must flank both horizontal sides of player")
	assert_true(min_y < p.global_position.y and max_y > p.global_position.y, "Enemies must flank both vertical sides of player")


func test_sfx_variants_and_music_tracks_and_settings() -> void:
	for sfx in ["attack_throw_cyber", "attack_throw_rail", "stab_hit_cyber", "stab_hit_rail", "rift_blink_cyber", "rift_blink_rail", "dash_cyber", "dash_rail"]:
		assert_true(ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % sfx), "Expected SFX variant WAV: %s" % sfx)
	for trk in ["ronin_shamisen_theme.ogg", "breakcore_overdrive_theme.ogg"]:
		assert_true(ResourceLoader.exists("res://assets/audio/music/%s" % trk), "Expected alt music track: %s" % trk)

	var tmp := "user://test_v9_settings.cfg"
	var payload := {
		"sync_enemy_skins": true,
		"boss_variant": GameConfig.BossVariant.APEX_CHIMERA,
		"sfx_rifle_variant": 2,
		"music_track_override": "ronin_shamisen",
	}
	assert_eq(SaveSystem.save_settings(payload, tmp), OK)
	var loaded := SaveSystem.load_settings(tmp)
	assert_true(bool(loaded.get("sync_enemy_skins", false)), "sync_enemy_skins should persist")
	assert_eq(int(loaded.get("boss_variant", 0)), GameConfig.BossVariant.APEX_CHIMERA, "boss_variant should persist")
	assert_eq(int(loaded.get("sfx_rifle_variant", 0)), 2, "sfx_rifle_variant should persist")
	assert_eq(str(loaded.get("music_track_override", "auto")), "ronin_shamisen", "music_track_override should persist")
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))


func test_enemy_turning_realism_and_rear_attack_delay() -> void:
	var bal := BalanceConfig.new()
	var enemy := EnemyBase.new()
	track(enemy)
	enemy.archetype = "void_cleaver"
	enemy.balance = bal
	enemy.turn_speed = 1.45
	enemy.cadence_scale = 0.70 # Area 5 scaling must NOT speed up turning
	enemy.facing_dir = Vector2.RIGHT
	enemy.global_position = Vector2(500.0, 260.0)

	var p := Node2D.new()
	track(p)
	p.global_position = Vector2(410.0, 260.0) # Directly BEHIND enemy (facing RIGHT)
	enemy.player = p

	var ai := VoidCleaverAI.new()
	track(ai)
	ai.setup(enemy)
	ai._cd_timer = 0.0
	ai.tick_ai(0.016)
	# Must NOT instant-snap facing behind or launch an attack instantly!
	assert_eq(ai.state, VoidCleaverAI.State.MOVE, "Enemy facing away from blinked player must turn before initiating directional attack")
	assert_true(enemy.facing_dir.x > 0.8, "Enemy must not snap 180 degrees in one frame")

	var front_windup := enemy.compute_attack_windup_duration(1.0, Vector2.RIGHT, false)
	var rear_windup := enemy.compute_attack_windup_duration(1.0, Vector2.LEFT, false)
	assert_gt(rear_windup, front_windup + 0.5, "Flanked/rear attack windup must incur turning penalty over front attack")


func test_heavy_guardian_siege_bastion_and_summon_hp_reduction() -> void:
	var bal := BalanceConfig.new()
	assert_true(bal.heavy_guardian_telegraph_duration >= 1.70, "Plain circular slam must be +0.5s slower (>= 1.70s)")
	assert_true(absf(bal.boss_summon_hp_scale - 0.45) < 0.01, "Boss summon HP scale must reduce add HP cleanly")

	# HeavyGuardian Siege Bastion uses Bull-Rush / Seismic Cone instead of opening with a plain circle
	var hg := EnemyBase.new()
	track(hg)
	hg.archetype = "heavy_guardian"
	hg.is_boss = false
	hg.balance = bal
	hg.move_speed = bal.heavy_guardian_speed
	hg.attack_damage = bal.heavy_guardian_damage
	hg.turn_speed = bal.heavy_guardian_turn_speed
	hg.facing_dir = Vector2.RIGHT
	hg.global_position = Vector2(300.0, 260.0)

	var p := Node2D.new()
	track(p)
	p.global_position = Vector2(430.0, 260.0)
	hg.player = p

	var ai := HeavyGuardianAI.new()
	track(ai)
	ai.setup(hg)
	ai._cd_timer = 0.0
	ai.tick_ai(0.016)
	assert_eq(ai.state, HeavyGuardianAI.State.TELEGRAPH, "Siege Bastion enters telegraph when facing target")
	assert_true(str(hg.telegraph_data.get("type", "")) in ["line", "arc"], "Siege Bastion must lead with Charge or Seismic Cone instead of boring circle spam")

	# Boss-spawned minions receive reduced HP
	var mgr := EnemyManager.new()
	track(mgr)
	mgr.balance = bal
	mgr.player = p
	var summon := mgr.spawn_boss_minion("void_cleaver", Vector2(500.0, 260.0), 5)
	assert_true(summon != null and summon.is_boss_summon, "spawn_boss_minion must mark enemy as is_boss_summon")
	var expected_full := bal.void_cleaver_hp * (1.0 + 4.0 * bal.enemy_area_hp_scale)
	assert_true(summon.max_health < expected_full * 0.55, "Boss-spawned minion must have substantially lower HP than Area-5 regular enemy")

	# Verify HitEffect configurations (both hunter_pierce directional & default normal) produce no Vector2 cast errors
	var hit_scene := load("res://scenes/effects/HitEffect.tscn") as PackedScene
	assert_true(hit_scene != null, "HitEffect.tscn must load")
	var fx1 := hit_scene.instantiate()
	track(fx1)
	fx1.configure({"kind": "hunter_pierce", "dir": Vector2.RIGHT})
	var fx2 := hit_scene.instantiate()
	track(fx2)
	fx2.configure({"kind": "enemy_hit"})

	# Verify Area 5 Boss damage does not 2-shot a 100-HP player
	var boss_unit := EnemyBase.new()
	track(boss_unit)
	boss_unit.archetype = "heavy_guardian"
	boss_unit.initialize(bal, null, p, null, 5, true)
	assert_true(boss_unit.attack_damage < 45.0, "Area 5 Boss base attack damage must be < 45 so attacks cannot 2-shot a 100-HP player")
	assert_true(boss_unit.attack_damage * 1.25 < 50.0, "Even strongest Boss attack multiplier must stay below 50 dmg")

	# Verify non-boss enemies in Area 4 & 5 attack slower (higher cadence_scale) than Area 3 & Boss
	var a3_unit := EnemyBase.new()
	track(a3_unit)
	a3_unit.archetype = "melee_hunter"
	a3_unit.initialize(bal, null, p, null, 3, false)
	var a4_unit := EnemyBase.new()
	track(a4_unit)
	a4_unit.archetype = "melee_hunter"
	a4_unit.initialize(bal, null, p, null, 4, false)
	var a5_unit := EnemyBase.new()
	track(a5_unit)
	a5_unit.archetype = "melee_hunter"
	a5_unit.initialize(bal, null, p, null, 5, false)
	assert_gt(a4_unit.cadence_scale, 1.05, "Area 4 non-boss enemies must have slower attack speed than Area 1")
	assert_gt(a5_unit.cadence_scale, a4_unit.cadence_scale, "Area 5 non-boss enemies must stay slower than Area 4")
	assert_gt(a4_unit.cadence_scale, a3_unit.cadence_scale, "Area 4 non-boss must be slower than Area 3")
	assert_true(boss_unit.cadence_scale < 0.85, "Boss Malakor keeps fast cadence_scale unaffected by non-boss slowdown")


func test_tank_directional_vulnerability_and_wall_crash_stun() -> void:
	var bal := BalanceConfig.new()
	var tank := EnemyBase.new()
	track(tank)
	tank.archetype = "heavy_guardian"
	tank.is_boss = false
	tank.balance = bal
	tank.max_health = 500.0
	tank.current_health = 500.0
	tank.move_speed = bal.heavy_guardian_speed
	tank.attack_damage = bal.heavy_guardian_damage
	tank.turn_speed = bal.heavy_guardian_turn_speed
	tank.facing_dir = Vector2.RIGHT
	tank.global_position = Vector2(GameConfig.ARENA_RECT.end.x - 45.0, 260.0)

	# 1. Directional weak-point scaling: Front = 1.0x, Side = 1.5x, Melee Backstab = 4.0x
	var dealt_front := tank.take_damage(20.0, {"attacker_pos": tank.global_position + Vector2(120.0, 0.0)})
	assert_true(absf(dealt_front - 20.0) < 0.05, "Front hit on Tank must stay 1.0x damage")
	var dealt_side := tank.take_damage(20.0, {"attacker_pos": tank.global_position + Vector2(0.0, 120.0)})
	assert_true(absf(dealt_side - 30.0) < 0.05, "Side flank hit on Tank must deal 1.5x damage")
	var dealt_bs := tank.take_damage(30.0, {"is_backstab": true, "attacker_pos": tank.global_position + Vector2(-90.0, 0.0)})
	var expected_bs := 30.0 * (4.0 / bal.backstab_multiplier)
	assert_true(absf(dealt_bs - expected_bs) < 0.05, "Melee Backstab on Tank must upgrade from 3.0x to 4.0x total")

	# 2. Committed Bull-Rush crashing into arena wall triggers 2.2s WALL_STUN
	var p := Node2D.new()
	track(p)
	p.global_position = Vector2(GameConfig.ARENA_RECT.end.x - 10.0, 420.0)
	tank.player = p

	var ai := HeavyGuardianAI.new()
	track(ai)
	ai.setup(tank)
	ai.state = HeavyGuardianAI.State.CHARGE_ATTACK
	ai._attack_dir = Vector2.RIGHT
	ai._state_timer = 0.65
	ai.tick_ai(0.10) # Drives past right boundary -> wall crash!
	assert_eq(ai.state, HeavyGuardianAI.State.WALL_STUN, "Tank charging into Arena wall must trigger WALL_STUN")
	assert_true(tank.is_stunned, "Tank is_stunned must be true during Wall-Crash stun")
	assert_true(absf(ai._state_timer - 2.2) < 0.05, "WALL_STUN duration must be ~2.2s")

	ai.tick_ai(2.25)
	assert_eq(ai.state, HeavyGuardianAI.State.MOVE, "Tank exits WALL_STUN smoothly after 2.2s")
	assert_false(tank.is_stunned, "is_stunned clears after Wall-Crash stun ends")


func test_musical_combat_engine_harmony_and_assets() -> void:
	for inst_file in [
		"pluck_koto_C3.wav", "pluck_koto_C4.wav", "pluck_koto_C5.wav",
		"warm_keys_C3.wav", "warm_keys_C4.wav", "warm_keys_C5.wav",
		"cello_bass_C2.wav", "cello_bass_C3.wav"
	]:
		assert_true(ResourceLoader.exists("res://assets/audio/music_sfx/%s" % inst_file), "Expected instrument sample: %s" % inst_file)
	assert_true(ResourceLoader.exists("res://assets/audio/music/reactive_score_theme.ogg"), "Expected Reactive Score track")

	var eng := MusicalCombatEngine.new()
	eng.set_active_track("reactive_score")
	var c0 := eng.get_current_chord()
	# Advance 1 full bar at 124 BPM (~1.94s -> 4 beats) -> Am -> F chord change!
	eng.tick(2.0)
	var c1 := eng.get_current_chord()
	assert_ne(c0, c1, "Bar progression must shift active chord (Am -> F)")

	# LMB Rifle produces non-cyber plucked koto notes; Melee uses cello_bass
	var n_rifle := eng.process_cue("rifle_shot")
	assert_eq(n_rifle.size(), 1, "Rifle shot emits single rhythmic pluck")
	assert_eq(str(n_rifle[0]["instrument"]), "pluck_koto")
	var n_melee := eng.process_cue("melee_slash", {"hit_count": 1})
	assert_eq(str(n_melee[0]["instrument"]), "cello_bass")

	# E Harpoon sequential piercing steps up through chord intervals
	var p1 := eng.process_cue("harpoon_pierce", {"index": 1})
	var p2 := eng.process_cue("harpoon_pierce", {"index": 2})
	var p3 := eng.process_cue("harpoon_pierce", {"index": 3})
	assert_true(int(p2[0]["midi"]) > int(p1[0]["midi"]) and int(p3[0]["midi"]) > int(p2[0]["midi"]), "Sequential Harpoon pierces must step up harmoniously")

	# Space Dash Mark Pop escalates pitch across reset chains
	var d1 := eng.process_cue("dash_mark_pop", {"chain": 1})
	var d2 := eng.process_cue("dash_mark_pop", {"chain": 3})
	assert_gt(int(d2[1]["midi"]), int(d1[1]["midi"]), "Chained Dash Resets must climb in pitch")

	# Backstab precision flourish triggers rich chord once, then debounces 0.35s
	var bs1 := eng.process_cue("backstab")
	assert_gt(bs1.size(), 2, "Backstab precision hit triggers multi-note resolving flourish")
	var bs2 := eng.process_cue("backstab")
	assert_eq(bs2.size(), 0, "Simultaneous second backstab must debounce cleanly")

	# Key transposition switches cleanly when track changes to F# Phrygian combat_theme
	eng.set_active_track("combat")
	var n_combat := eng.process_cue("rifle_shot")
	assert_eq(int(eng.get_active_profile()["root"]), 54, "combat_theme must lock root to F#3 (MIDI 54)")
	assert_gt(n_combat.size(), 0)

	# PauseMenu must expose SfxPresetOption and all 5 attack SFX variations (including Musical Acoustic id=4)
	var pm_scene := ResourceLoader.load("res://scenes/ui/PauseMenu.tscn") as PackedScene
	assert_true(pm_scene != null)
	var pm := pm_scene.instantiate()
	track(pm)
	var st := Engine.get_main_loop() as SceneTree
	assert_true(st != null and st.root != null)
	st.root.add_child(pm)
	var preset_opt := pm.get_node_or_null("Center/Panel/VBox/SettingsGrid/SfxPresetOption") as OptionButton
	assert_true(preset_opt != null, "PauseMenu must expose SfxPresetOption")
	assert_eq(preset_opt.item_count, 6, "SfxPresetOption should list 5 sound packs plus Custom (Mixed)")
	var rifle_opt := pm.get_node_or_null("Center/Panel/VBox/SettingsGrid/RifleSfxOption") as OptionButton
	assert_true(rifle_opt != null, "PauseMenu must expose RifleSfxOption")
	assert_eq(rifle_opt.item_count, 5, "Attack SFX options must offer Classic, Kinetic, Rail, Sekiro, and Musical (Acoustic)")
	assert_eq(rifle_opt.get_item_id(4), AudioManager.VARIANT_MUSICAL)


func test_sekiro_steel_and_blade_sfx_assets_and_deflections() -> void:
	for steel_wav in [
		"attack_throw_steel_0", "attack_throw_steel_1", "attack_throw_steel_2",
		"stab_hit_steel_0", "stab_hit_steel_1", "stab_hit_steel_2",
		"backstab_crit_steel", "rift_throw_steel_0", "rift_blink_steel", "rift_spin_steel",
		"hunter_throw_steel", "harpoon_pierce_steel_0", "harpoon_pierce_steel_1", "harpoon_pierce_steel_2",
		"dash_steel_0", "dash_reset_steel", "dash_empower_steel", "mark_pop_steel",
		"blade_storm_start_steel", "blade_storm_tick_steel",
		"parry_light_steel", "parry_heavy_steel", "parry_perfect_steel",
		"enemy_attack_steel", "player_hurt_steel", "boss_slam_steel",
	]:
		assert_true(ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % steel_wav), "Expected Sekiro Steel WAV: %s" % steel_wav)

	assert_eq(GameEvents.combat_music_mode, GameConfig.CombatMusicMode.OFF, "Background musical overlay must default to OFF so packs never overlap")

	# Verify mutually exclusive sound pack selection on AudioManager
	var prev_r: int = AudioManager.sfx_rifle_variant
	var prev_m: int = AudioManager.sfx_melee_variant
	var prev_q: int = AudioManager.sfx_rift_variant
	var prev_d: int = AudioManager.sfx_dash_variant

	AudioManager.set_all_attack_sfx_variant(AudioManager.VARIANT_SEKIRO)
	assert_eq(AudioManager.get_unified_attack_sfx_variant(), AudioManager.VARIANT_SEKIRO)
	AudioManager.play_sfx("attack_throw")
	AudioManager.play_sfx("parry_perfect")

	AudioManager.set_all_attack_sfx_variant(AudioManager.VARIANT_MUSICAL)
	assert_eq(AudioManager.get_unified_attack_sfx_variant(), AudioManager.VARIANT_MUSICAL)
	AudioManager.play_sfx("attack_throw")
	AudioManager.play_sfx("harpoon_pierce")
	AudioManager.play_sfx("dash")
	AudioManager.play_sfx("backstab_crit")

	AudioManager.set_attack_sfx_variants(prev_r, prev_m, prev_q, prev_d)
