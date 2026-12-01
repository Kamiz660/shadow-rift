class_name PauseMenu
extends CanvasLayer

## Pause & Settings overlay triggered by Esc with smooth fade/scale transition.
## Includes Audio/Feel settings AND a live Dev Options UI switcher.

signal resume_requested()
signal retry_requested()
signal main_menu_requested()

@onready var _backdrop: ColorRect = $Backdrop
@onready var _panel: PanelContainer = $Center/Panel
@onready var _master_slider: HSlider = $Center/Panel/VBox/SettingsGrid/MasterSlider
@onready var _sfx_slider: HSlider = $Center/Panel/VBox/SettingsGrid/SfxSlider
@onready var _mute_check: CheckButton = $Center/Panel/VBox/SettingsGrid/MuteCheck
@onready var _shake_check: CheckButton = $Center/Panel/VBox/SettingsGrid/ShakeCheck
@onready var _tutorial_check: CheckButton = $Center/Panel/VBox/SettingsGrid/TutorialCheck

@onready var _layout_opt: OptionButton = $Center/Panel/VBox/DevGrid/LayoutOption
@onready var _ult_opt: OptionButton = $Center/Panel/VBox/DevGrid/UltStyleOption
@onready var _skin_opt: OptionButton = $Center/Panel/VBox/DevGrid/SkinOption
@onready var _arena_style_opt: OptionButton = $Center/Panel/VBox/DevGrid/ArenaStyleOption
@onready var _dmg_num_check: CheckButton = $Center/Panel/VBox/DevGrid/DmgNumCheck
@onready var _debug_cone_check: CheckButton = $Center/Panel/VBox/DevGrid/DebugConeCheck
@onready var _level_lbl: Label = $Center/Panel/VBox/DevGrid/DebugLevelLbl
@onready var _level_row: HBoxContainer = $Center/Panel/VBox/DevGrid/DebugLevelRow
@onready var _level_opt: OptionButton = $Center/Panel/VBox/DevGrid/DebugLevelRow/LevelOption
@onready var _jump_btn: Button = $Center/Panel/VBox/DevGrid/DebugLevelRow/JumpBtn
@onready var _resume_btn: Button = $Center/Panel/VBox/Buttons/ResumeButton
@onready var _retry_btn: Button = $Center/Panel/VBox/Buttons/RetryButton
@onready var _menu_btn: Button = $Center/Panel/VBox/Buttons/MenuButton

var _tween: Tween = null


func _ready() -> void:
	_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BORDER_SUBTLE, 28.0, 22.0, 12, 1))
	UITheme.style_button(_resume_btn, "primary")
	UITheme.style_button(_retry_btn, "secondary")
	UITheme.style_button(_menu_btn, "ghost")

	_layout_opt.clear()
	_layout_opt.add_item("Classic Bottom-Center", GameConfig.HudLayoutPreset.CLASSIC_BOTTOM_CENTER)
	_layout_opt.add_item("Tactical Bottom-Left", GameConfig.HudLayoutPreset.TACTICAL_BOTTOM_LEFT)
	_layout_opt.add_item("Minimal Top-Corner", GameConfig.HudLayoutPreset.MINIMAL_TOP_CORNER)

	_ult_opt.clear()
	_ult_opt.add_item("Liquid Wave Ult Icon", GameConfig.UltMeterStyle.FLASHY_REACTOR_BAR)
	_ult_opt.add_item("Clean Minimal Ult Icon", GameConfig.UltMeterStyle.CIRCULAR_RIFT_CORE)

	_skin_opt.clear()
	_skin_opt.add_item("Cyber-Ninja (Vector + Scarf)", GameConfig.PlayerSkin.CYBER_NINJA)
	_skin_opt.add_item("Spectral Hologram (Shader)", GameConfig.PlayerSkin.SPECTRAL_HOLOGRAM)
	_skin_opt.add_item("Void Ronin (Noise Cloak)", GameConfig.PlayerSkin.VOID_RONIN)
	_skin_opt.add_item("Neon Wireframe (Additive Rig)", GameConfig.PlayerSkin.NEON_WIREFRAME)

	_arena_style_opt.clear()
	_arena_style_opt.add_item("Style A: Cyber-Obsidian", GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN)
	_arena_style_opt.add_item("Auto (Obsidian -> Void)", GameConfig.ArenaVisualStyle.AUTO_BY_AREA)
	_arena_style_opt.add_item("Style B: Reactive Void", GameConfig.ArenaVisualStyle.STYLE_B_REACTIVE_VOID)

	_level_opt.clear()
	_level_opt.add_item("Area 1: Shadow Courtyard", 1)
	_level_opt.add_item("Area 2: Abyssal Vault", 2)
	_level_opt.add_item("Area 3: Crimson Sanctum", 3)
	_level_opt.add_item("Area 4: Phantom Mire", 4)
	_level_opt.add_item("Area 5: Throne (Wave 1)", 5)
	_level_opt.add_item("Area 5: Boss Malakor", 6)
	UITheme.style_button(_jump_btn, "primary")

	sync_from_state()


func open_animated(from_main_menu: bool = false) -> void:
	_retry_btn.visible = not from_main_menu
	_menu_btn.visible = not from_main_menu
	_level_lbl.visible = not from_main_menu
	_level_row.visible = not from_main_menu
	_resume_btn.text = "Back" if from_main_menu else "Resume"
	var title_lbl := get_node_or_null("Center/Panel/VBox/Title") as Label
	if title_lbl != null:
		title_lbl.text = "SETTINGS" if from_main_menu else "PAUSED & SETTINGS"

	sync_from_state()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	show()
	_backdrop.modulate.a = 0.0
	_panel.modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.94, 0.94)

	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_backdrop, "modulate:a", 1.0, 0.18)
	_tween.parallel().tween_property(_panel, "modulate:a", 1.0, 0.18)
	_tween.parallel().tween_property(_panel, "scale", Vector2.ONE, 0.18)


func close_animated(on_done: Callable) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_panel.pivot_offset = _panel.size * 0.5
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(_backdrop, "modulate:a", 0.0, 0.13)
	_tween.parallel().tween_property(_panel, "modulate:a", 0.0, 0.13)
	_tween.parallel().tween_property(_panel, "scale", Vector2(0.95, 0.95), 0.13)
	_tween.tween_callback(func() -> void:
		hide()
		if on_done.is_valid():
			on_done.call()
	)


func sync_from_state() -> void:
	_master_slider.set_value_no_signal(AudioManager.master_volume)
	_sfx_slider.set_value_no_signal(AudioManager.sfx_volume)
	_mute_check.set_pressed_no_signal(AudioManager.muted)
	_shake_check.set_pressed_no_signal(GameEvents.screen_shake_enabled)
	_tutorial_check.set_pressed_no_signal(GameEvents.tutorial_enabled)

	_layout_opt.select(clampi(GameEvents.hud_layout_preset, 0, 2))
	_ult_opt.select(clampi(GameEvents.ult_meter_style, 0, 1))
	_skin_opt.select(clampi(GameEvents.player_skin, 0, 3))
	_select_option_by_id(_arena_style_opt, GameEvents.arena_visual_style)
	_dmg_num_check.set_pressed_no_signal(GameEvents.show_damage_numbers)
	_debug_cone_check.set_pressed_no_signal(GameEvents.show_debug_cones)


func _select_option_by_id(opt: OptionButton, target_id: int) -> void:
	for idx in range(opt.item_count):
		if opt.get_item_id(idx) == target_id:
			opt.select(idx)
			return
	if opt.item_count > 0:
		opt.select(0)


func _save_all_settings() -> void:
	var data := GameEvents.export_settings()
	var audio := AudioManager.export_audio_settings()
	for k in audio.keys():
		data[k] = audio[k]
	SaveSystem.save_settings(data)


func _on_audio_changed(_val: Variant = null) -> void:
	AudioManager.set_audio_settings(
		_master_slider.value,
		_sfx_slider.value,
		_mute_check.button_pressed
	)
	_save_all_settings()


func _on_dev_option_changed(_val: Variant = null) -> void:
	GameEvents.apply_settings({
		"hud_layout_preset": _layout_opt.get_selected_id(),
		"ult_meter_style": _ult_opt.get_selected_id(),
		"player_skin": _skin_opt.get_selected_id(),
		"arena_visual_style": _arena_style_opt.get_selected_id(),
		"show_damage_numbers": _dmg_num_check.button_pressed,
		"show_debug_cones": _debug_cone_check.button_pressed,
		"screen_shake_enabled": _shake_check.button_pressed,
		"tutorial_enabled": _tutorial_check.button_pressed,
	})
	_save_all_settings()


func _on_resume_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	resume_requested.emit()


func _on_retry_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	retry_requested.emit()


func _on_jump_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	var id := _level_opt.get_selected_id()
	var area_idx := 5 if id == 6 else clampi(id, 1, GameConfig.TOTAL_AREAS)
	var start_boss := (id == 6)
	GameEvents.debug_jump_requested.emit(area_idx, start_boss)


func _on_menu_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	main_menu_requested.emit()
