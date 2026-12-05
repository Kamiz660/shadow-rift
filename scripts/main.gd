extends Node

## Root scene controller. Wires Arena, RunManager, WaveManager, TutorialManager,
## AbilityManager, TransitionOverlay, BossIntroOverlay, Reticle, and UI layers.

@onready var _arena: Arena = $Arena
@onready var _run_manager: RunManager = $RunManager
@onready var _wave_manager: WaveManager = $WaveManager
@onready var _tutorial_manager: TutorialManager = $TutorialManager
@onready var _ability_manager: AbilityManager = $AbilityManager

@onready var _hud: HUD = $HUD
@onready var _tutorial_overlay: TutorialOverlay = $TutorialOverlay
@onready var _transition_overlay: TransitionOverlay = $TransitionOverlay
@onready var _boss_intro: BossIntroOverlay = $BossIntroOverlay
@onready var _main_menu: MainMenu = $MainMenu
@onready var _pause_menu: PauseMenu = $PauseMenu
@onready var _upgrade_screen: UpgradeScreen = $UpgradeScreen
@onready var _game_over_screen: GameOverScreen = $GameOverScreen
@onready var _victory_screen: VictoryScreen = $VictoryScreen


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for gameplay_node in [_arena, _run_manager, _wave_manager, _tutorial_manager, _ability_manager, _hud, _tutorial_overlay, _transition_overlay]:
		if gameplay_node != null:
			gameplay_node.process_mode = Node.PROCESS_MODE_PAUSABLE
	ControlsConfig.ensure_actions_registered()
	_load_persisted_settings()

	_run_manager.setup(_arena, _ability_manager, _wave_manager, _tutorial_manager)
	_hud.bind_ability_manager(_ability_manager)

	_run_manager.show_upgrade_choices.connect(_on_show_upgrades)
	_run_manager.run_ended.connect(_on_run_ended)
	_run_manager.area_transition_requested.connect(_on_area_transition_requested)
	GameEvents.boss_spawned.connect(_on_boss_spawned)
	GameEvents.debug_jump_requested.connect(_on_debug_jump_requested)

	_tutorial_overlay.skip_requested.connect(_run_manager.skip_tutorial)

	_main_menu.continue_requested.connect(_continue_game)
	_main_menu.new_run_requested.connect(_new_run_game)
	_main_menu.settings_requested.connect(_open_menu_settings)
	_main_menu.quit_requested.connect(func() -> void: get_tree().quit())

	_pause_menu.resume_requested.connect(_resume_from_pause)
	_pause_menu.retry_requested.connect(_retry_from_pause)
	_pause_menu.main_menu_requested.connect(_return_to_menu)

	_upgrade_screen.upgrade_selected.connect(func(upg: UpgradeData) -> void:
		_hud.show()
		_arena.reticle.set_active(true)
		_run_manager.apply_selected_upgrade(upg)
	)
	_upgrade_screen.reroll_requested.connect(_run_manager.reroll_upgrades)
	_upgrade_screen.decline_for_gold_requested.connect(func() -> void:
		_hud.show()
		_arena.reticle.set_active(true)
		_run_manager.decline_upgrades_for_gold()
	)

	_game_over_screen.retry_requested.connect(_continue_game)
	_game_over_screen.main_menu_requested.connect(_return_to_menu)

	_victory_screen.play_again_requested.connect(_continue_game)
	_victory_screen.main_menu_requested.connect(_return_to_menu)

	_return_to_menu()


func _unhandled_input(event: InputEvent) -> void:
	if _boss_intro.is_intro_active():
		return
	if event.is_action_pressed("pause"):
		if _run_manager.state == RunManager.RunState.MENU and _pause_menu.visible:
			_close_menu_settings()
			get_viewport().set_input_as_handled()
		elif _run_manager.state == RunManager.RunState.PLAYING or _run_manager.state == RunManager.RunState.TUTORIAL:
			_open_pause()
			get_viewport().set_input_as_handled()
		elif _run_manager.state == RunManager.RunState.PAUSED:
			_resume_from_pause()
			get_viewport().set_input_as_handled()


func _load_persisted_settings() -> void:
	var saved := SaveSystem.load_settings()
	if saved.is_empty():
		return
	GameEvents.apply_settings(saved)
	AudioManager.apply_audio_settings(saved)


func _hide_all_overlays() -> void:
	_main_menu.hide()
	_pause_menu.hide()
	_upgrade_screen.hide()
	_game_over_screen.hide()
	_victory_screen.hide()
	_tutorial_overlay.hide()


func _return_to_menu() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	_transition_overlay.cancel_transition()
	_run_manager.cancel_pending_transition()
	_wave_manager.stop()
	_tutorial_manager.cancel_tutorial()
	_arena.clear_arena_objects()
	_arena.player.set_controls_enabled(false)
	_arena.player.visible = false
	_arena.reticle.set_active(false)
	_run_manager.state = RunManager.RunState.MENU
	GameEvents.run_state_changed.emit("MENU")
	_hide_all_overlays()
	_hud.hide()
	_main_menu.refresh_state(SaveSystem.load_ult_charge(), SaveSystem.load_has_played())
	_main_menu.show()


func _continue_game() -> void:
	_start_game(true, false, 1, false)


func _new_run_game() -> void:
	_start_game(false, false, GameEvents.debug_start_area, GameEvents.debug_start_boss)


func _start_game(force_skip_tutorial: bool, force_tutorial: bool, start_area: int = 1, start_boss: bool = false) -> void:
	_transition_overlay.cancel_transition()
	_tutorial_manager.cancel_tutorial()
	_hide_all_overlays()
	_hud.show()
	_arena.player.visible = true
	_arena.reticle.set_active(true)
	_run_manager.start_new_run(force_skip_tutorial, force_tutorial, start_area, start_boss)


func _on_debug_jump_requested(area_index: int, start_boss: bool) -> void:
	_transition_overlay.cancel_transition()
	_pause_menu.hide()
	_hide_all_overlays()
	_hud.show()
	_arena.reticle.set_active(true)
	_run_manager.jump_to_area(area_index, start_boss)


func _retry_from_pause() -> void:
	_pause_menu.hide()
	get_tree().paused = false
	_continue_game()


func _open_menu_settings() -> void:
	_main_menu.set_settings_open(true)
	_pause_menu.open_animated(true)


func _close_menu_settings() -> void:
	_pause_menu.close_animated(func() -> void:
		_main_menu.set_settings_open(false)
	)


func _open_pause() -> void:
	_run_manager.resume_state = _run_manager.state
	_run_manager.state = RunManager.RunState.PAUSED
	get_tree().paused = true
	GameEvents.run_state_changed.emit("PAUSED")
	_arena.reticle.set_active(false)
	_pause_menu.open_animated(false)


func _resume_from_pause() -> void:
	if _run_manager.state == RunManager.RunState.MENU:
		_close_menu_settings()
		return
	_pause_menu.close_animated(func() -> void:
		get_tree().paused = false
		_run_manager.state = _run_manager.resume_state
		_run_manager.flush_pending_transition()
		GameEvents.run_state_changed.emit("PLAYING" if _run_manager.state == RunManager.RunState.PLAYING else "TUTORIAL")
		_arena.reticle.set_active(true)
	)


func _on_area_transition_requested(area_idx: int, theme: Dictionary, on_mid: Callable, on_done: Callable) -> void:
	_transition_overlay.play_area_transition(area_idx, theme, on_mid, on_done)


func _on_boss_spawned(_boss: Node, boss_name: String) -> void:
	_arena.reticle.set_active(false)
	_boss_intro.play_boss_intro(boss_name, func() -> void:
		_arena.reticle.set_active(true)
	)


func _on_show_upgrades(choices: Array[UpgradeData], decline_gold: int, current_gold: int, reroll_cost: int) -> void:
	_hud.hide()
	_arena.reticle.set_active(false)
	_upgrade_screen.show_choices(choices, decline_gold, current_gold, reroll_cost)


func _on_run_ended(victory: bool, area_reached: int, ult_charge: float, gold_earned: int, summary: Dictionary = {}) -> void:
	_hud.hide()
	_arena.reticle.set_active(false)
	if victory:
		_victory_screen.show_victory(ult_charge, gold_earned, summary)
	else:
		_game_over_screen.show_result(area_reached, ult_charge, gold_earned, summary)
