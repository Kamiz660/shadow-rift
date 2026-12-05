class_name RunManager
extends Node

## Orchestrates run state (Menu -> Tutorial / Playing -> Upgrade -> Victory/GameOver),
## Gold economy (decline + reroll), micro-hitstop, Ult carryover, and transitions.

signal show_upgrade_choices(choices: Array[UpgradeData], decline_gold: int, current_gold: int, reroll_cost: int)
signal run_ended(victory: bool, area_reached: int, ult_charge: float, gold_earned: int, summary: Dictionary)
signal area_transition_requested(area_index: int, theme: Dictionary, on_midpoint: Callable, on_finished: Callable)

enum RunState { MENU, TUTORIAL, PLAYING, UPGRADING, PAUSED, GAME_OVER, VICTORY }

var balance: BalanceConfig = preload("res://resources/balance/default_balance.tres")
var state: RunState = RunState.MENU
var resume_state: RunState = RunState.PLAYING
var current_area: int = 1
var gold: int = 0
var upgrade_pool: Array[UpgradeData] = []
var upgrade_manager := UpgradeManager.new()
var metrics := RunMetrics.new()

var _arena: Arena = null
var _ability_manager: AbilityManager = null
var _wave_manager: WaveManager = null
var _tutorial_manager: TutorialManager = null
var _hitstop_active: bool = false
var _transition_id: int = 0
var _pending_transition_done: Callable = Callable()


func setup(p_arena: Arena, p_ability_mgr: AbilityManager, p_wave_mgr: WaveManager, p_tut_mgr: TutorialManager) -> void:
	_arena = p_arena
	_ability_manager = p_ability_mgr
	_wave_manager = p_wave_mgr
	_tutorial_manager = p_tut_mgr
	upgrade_pool = UpgradeSelector.load_all_upgrades()

	if not _wave_manager.area_cleared.is_connected(_on_area_cleared):
		_wave_manager.area_cleared.connect(_on_area_cleared)
	if not _tutorial_manager.tutorial_finished.is_connected(_on_tutorial_finished):
		_tutorial_manager.tutorial_finished.connect(_on_tutorial_finished)
	if not GameEvents.player_died.is_connected(_on_player_died):
		GameEvents.player_died.connect(_on_player_died)
	if not GameEvents.damage_dealt.is_connected(_on_damage_dealt):
		GameEvents.damage_dealt.connect(_on_damage_dealt)
	if not GameEvents.enemy_killed.is_connected(_on_enemy_killed):
		GameEvents.enemy_killed.connect(_on_enemy_killed)
	if not GameEvents.player_shot_fired.is_connected(_on_shot_fired):
		GameEvents.player_shot_fired.connect(_on_shot_fired)
	if not GameEvents.player_shot_landed.is_connected(_on_shot_landed):
		GameEvents.player_shot_landed.connect(_on_shot_landed)
	if not GameEvents.dash_reset_triggered.is_connected(_on_dash_reset):
		GameEvents.dash_reset_triggered.connect(_on_dash_reset)
	if not GameEvents.mark_popped.is_connected(_on_mark_popped):
		GameEvents.mark_popped.connect(_on_mark_popped)


func _process(delta: float) -> void:
	if state == RunState.PLAYING:
		flush_pending_transition()
		metrics.tick(delta)


func cancel_pending_transition() -> void:
	_transition_id += 1
	_pending_transition_done = Callable()


func flush_pending_transition() -> void:
	if state == RunState.PLAYING and _pending_transition_done.is_valid():
		var cb := _pending_transition_done
		_pending_transition_done = Callable()
		cb.call()


func start_new_run(
	force_skip_tutorial: bool = false,
	force_tutorial: bool = false,
	start_area_override: int = 1,
	start_boss_override: bool = false
) -> void:
	cancel_pending_transition()
	Engine.time_scale = 1.0
	_hitstop_active = false
	get_tree().paused = false
	current_area = clampi(start_area_override, 1, GameConfig.TOTAL_AREAS)
	gold = 0
	metrics.reset()
	upgrade_manager.reset()
	_arena.clear_arena_objects()
	GameEvents.gold_changed.emit(gold)
	SaveSystem.save_has_played(true)

	var saved_ult := SaveSystem.load_ult_charge()
	var player := _arena.player
	var enemies := _arena.enemies_layer

	_ability_manager.initialize(
		balance,
		player,
		upgrade_manager,
		enemies.get_active_enemies,
		_arena.projectiles_layer,
		saved_ult
	)
	enemies.setup(balance, _ability_manager.mark_system, player, _arena.projectiles_layer, _arena.pickups_layer)
	_wave_manager.setup(enemies)

	player.global_position = GameConfig.ARENA_RECT.get_center()
	player.initialize(balance, upgrade_manager, _ability_manager, enemies.get_active_enemies, _arena.projectiles_layer)
	player.set_controls_enabled(true)

	var theme := GameConfig.get_area_theme(current_area)
	GameEvents.area_started.emit(current_area, theme)

	var run_tutorial := (GameEvents.tutorial_enabled or force_tutorial) and not force_skip_tutorial and current_area == 1 and not start_boss_override
	if run_tutorial:
		state = RunState.TUTORIAL
		resume_state = RunState.TUTORIAL
		GameEvents.run_state_changed.emit("TUTORIAL")
		player.play_rebirth()
		_tutorial_manager.start_tutorial(player, enemies, _ability_manager)
	else:
		var start_wave := 1 if (start_boss_override and current_area == GameConfig.TOTAL_AREAS) else 0
		_enter_area_with_transition(current_area, true, start_wave)


func jump_to_area(area_index: int, start_boss: bool = false) -> void:
	if _arena == null or _wave_manager == null or _ability_manager == null:
		return
	cancel_pending_transition()
	Engine.time_scale = 1.0
	_hitstop_active = false
	get_tree().paused = false
	if _tutorial_manager != null:
		_tutorial_manager.cancel_tutorial()
	_wave_manager.stop()
	current_area = clampi(area_index, 1, GameConfig.TOTAL_AREAS)
	_arena.clear_arena_objects()
	_ability_manager.reset_between_areas()
	_arena.player.global_position = GameConfig.ARENA_RECT.get_center()
	_arena.player.heal(_arena.player.max_health)
	_arena.player.visible = true
	_arena.player.set_controls_enabled(true)
	state = RunState.PLAYING
	resume_state = RunState.PLAYING
	var start_wave := 1 if (start_boss and current_area == GameConfig.TOTAL_AREAS) else 0
	GameEvents.run_state_changed.emit("PLAYING")
	_wave_manager.start_area(current_area, 0.35, start_wave)


func skip_tutorial() -> void:
	if _tutorial_manager != null and state == RunState.TUTORIAL:
		_tutorial_manager.skip_tutorial()


func apply_selected_upgrade(upgrade: UpgradeData) -> void:
	if upgrade == null or _arena == null:
		return
	upgrade_manager.apply_upgrade(upgrade)
	if upgrade.category == "heal" or upgrade.heal_amount > 0.0 or upgrade.max_health_add != 0.0:
		_arena.player.refresh_max_health(upgrade.heal_amount)
	GameEvents.upgrade_chosen.emit(upgrade)
	_advance_to_next_area()


func reroll_upgrades() -> void:
	if state != RunState.UPGRADING or gold < balance.upgrade_reroll_cost:
		return
	gold -= balance.upgrade_reroll_cost
	GameEvents.gold_changed.emit(gold)
	var hp_ratio := _arena.player.current_health / maxf(1.0, _arena.player.max_health)
	var choices := UpgradeSelector.roll_choices(upgrade_pool, upgrade_manager, hp_ratio, 3)
	show_upgrade_choices.emit(choices, balance.upgrade_decline_gold, gold, balance.upgrade_reroll_cost)


func decline_upgrades_for_gold() -> void:
	if _arena == null:
		return
	gold += balance.upgrade_decline_gold
	GameEvents.gold_changed.emit(gold)
	_advance_to_next_area()


func _advance_to_next_area() -> void:
	current_area += 1
	_enter_area_with_transition(current_area, false)


func _enter_area_with_transition(area_idx: int, play_rebirth: bool, starting_wave_idx: int = 0) -> void:
	cancel_pending_transition()
	var tid := _transition_id
	var theme := GameConfig.get_area_theme(area_idx)
	state = RunState.PLAYING
	resume_state = RunState.PLAYING
	get_tree().paused = false
	_arena.player.set_controls_enabled(false)

	var on_mid := func() -> void:
		if tid != _transition_id:
			return
		_arena.clear_arena_objects()
		_ability_manager.reset_between_areas()
		_arena.player.global_position = GameConfig.ARENA_RECT.get_center()
		GameEvents.area_started.emit(area_idx, theme)

	var finish_entry := func() -> void:
		if tid != _transition_id:
			return
		_arena.player.set_controls_enabled(true)
		if play_rebirth:
			_arena.player.play_rebirth()
		GameEvents.run_state_changed.emit("PLAYING")
		_wave_manager.start_area(area_idx, balance.area_intro_breather, starting_wave_idx)

	var on_done := func() -> void:
		if tid != _transition_id:
			return
		if state == RunState.PAUSED:
			_pending_transition_done = finish_entry
			return
		if state != RunState.PLAYING:
			return
		finish_entry.call()

	area_transition_requested.emit(area_idx, theme, on_mid, on_done)


func _on_tutorial_finished(_skipped: bool) -> void:
	state = RunState.PLAYING
	resume_state = RunState.PLAYING
	GameEvents.run_state_changed.emit("PLAYING")
	_wave_manager.start_area(1, balance.area_intro_breather)


func _on_area_cleared(area_index: int) -> void:
	Engine.time_scale = 1.0
	_hitstop_active = false
	if state != RunState.PLAYING:
		return
	if area_index >= GameConfig.TOTAL_AREAS:
		state = RunState.VICTORY
		_arena.player.set_controls_enabled(false)
		GameEvents.run_state_changed.emit("VICTORY")
		run_ended.emit(true, area_index, _ability_manager.ult_charge, gold, metrics.to_summary(true))
		return

	state = RunState.UPGRADING
	_arena.player.set_controls_enabled(false)
	get_tree().paused = true
	var hp_ratio := _arena.player.current_health / maxf(1.0, _arena.player.max_health)
	var choices := UpgradeSelector.roll_choices(upgrade_pool, upgrade_manager, hp_ratio, 3)
	GameEvents.run_state_changed.emit("UPGRADING")
	show_upgrade_choices.emit(choices, balance.upgrade_decline_gold, gold, balance.upgrade_reroll_cost)


func _on_player_died() -> void:
	Engine.time_scale = 1.0
	_hitstop_active = false
	if state != RunState.PLAYING:
		return
	state = RunState.GAME_OVER
	_wave_manager.stop()
	_arena.player.set_controls_enabled(false)
	SaveSystem.save_ult_charge(_ability_manager.ult_charge)
	GameEvents.run_state_changed.emit("GAME_OVER")
	run_ended.emit(false, current_area, _ability_manager.ult_charge, gold, metrics.to_summary(false))


func _on_damage_dealt(target: Node, amount: float, is_backstab: bool, is_mark_pop: bool, _hit_pos: Vector2) -> void:
	if (state != RunState.PLAYING and state != RunState.TUTORIAL) or _ability_manager == null:
		return
	if target != null and target.is_in_group("player") and state == RunState.PLAYING:
		metrics.record_damage_taken(amount)
	if target != null and target.is_in_group("enemies"):
		if state == RunState.PLAYING:
			metrics.record_damage_dealt(amount, is_backstab)
			_ability_manager.add_ult_charge(balance.ult_charge_per_hit)
		if (is_backstab or is_mark_pop) and not _hitstop_active:
			_trigger_hitstop(0.032)


func _trigger_hitstop(duration_sec: float) -> void:
	_hitstop_active = true
	Engine.time_scale = 0.08
	var t := get_tree().create_timer(duration_sec, true, false, true)
	t.timeout.connect(func() -> void:
		Engine.time_scale = 1.0
		_hitstop_active = false
	)


func _on_enemy_killed(_enemy: Node, _world_pos: Vector2) -> void:
	if state != RunState.PLAYING or _ability_manager == null:
		return
	metrics.record_kill()
	_ability_manager.add_ult_charge(balance.ult_charge_per_kill)
	if _ability_manager.blade_storm.is_active and upgrade_manager.has_augment("blade_storm_lifesteal"):
		_arena.player.heal(6.0)


func _on_shot_fired(_kind: String) -> void:
	if state == RunState.PLAYING:
		metrics.record_shot_fired()


func _on_shot_landed(_kind: String) -> void:
	if state == RunState.PLAYING:
		metrics.record_shot_landed()


func _on_dash_reset() -> void:
	if state == RunState.PLAYING:
		metrics.record_dash_reset()


func _on_mark_popped(_target_id: int, _world_pos: Vector2) -> void:
	if state == RunState.PLAYING:
		metrics.record_mark_pop()
