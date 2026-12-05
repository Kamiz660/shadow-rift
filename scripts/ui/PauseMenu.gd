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
@onready var _music_slider: HSlider = $Center/Panel/VBox/SettingsGrid/MusicSlider
@onready var _mute_check: CheckButton = $Center/Panel/VBox/SettingsGrid/MuteCheck
@onready var _shake_check: CheckButton = $Center/Panel/VBox/SettingsGrid/ShakeCheck
@onready var _tutorial_check: CheckButton = $Center/Panel/VBox/SettingsGrid/TutorialCheck
@onready var _music_track_opt: OptionButton = $Center/Panel/VBox/SettingsGrid/MusicTrackOption
@onready var _rifle_sfx_opt: OptionButton = $Center/Panel/VBox/SettingsGrid/RifleSfxOption
@onready var _melee_sfx_opt: OptionButton = $Center/Panel/VBox/SettingsGrid/MeleeSfxOption
@onready var _rift_sfx_opt: OptionButton = $Center/Panel/VBox/SettingsGrid/RiftSfxOption
@onready var _dash_sfx_opt: OptionButton = $Center/Panel/VBox/SettingsGrid/DashSfxOption
@onready var _sfx_preset_opt: OptionButton = $Center/Panel/VBox/SettingsGrid/SfxPresetOption

@onready var _layout_opt: OptionButton = $Center/Panel/VBox/DevGrid/LayoutOption
@onready var _ult_opt: OptionButton = $Center/Panel/VBox/DevGrid/UltStyleOption
@onready var _skin_opt: OptionButton = $Center/Panel/VBox/DevGrid/SkinOption
@onready var _sync_enemy_skin_check: CheckButton = $Center/Panel/VBox/DevGrid/SyncEnemySkinCheck
@onready var _arena_style_opt: OptionButton = $Center/Panel/VBox/DevGrid/ArenaStyleOption
@onready var _boss_variant_opt: OptionButton = $Center/Panel/VBox/DevGrid/BossVariantOption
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

	_boss_variant_opt.clear()
	_boss_variant_opt.add_item("Combined Regent (All Patterns)", GameConfig.BossVariant.COMBINED_REGENT)
	_boss_variant_opt.add_item("Apex Chimera (Enemy Combos)", GameConfig.BossVariant.APEX_CHIMERA)
	_boss_variant_opt.add_item("Void Executioner (Skill Rings)", GameConfig.BossVariant.VOID_EXECUTIONER)

	_populate_music_tracks()
	for sfx_opt in [_rifle_sfx_opt, _melee_sfx_opt, _rift_sfx_opt, _dash_sfx_opt]:
		sfx_opt.clear()
		sfx_opt.add_item("Classic", 0)
		sfx_opt.add_item("Kinetic Pulse", 1)
		sfx_opt.add_item("Heavy Rail", 2)
		sfx_opt.add_item("Steel & Blade (Sekiro)", 3)
		sfx_opt.add_item("Musical (Acoustic)", 4)

	_sfx_preset_opt.clear()
	_sfx_preset_opt.add_item("Steel & Blade (Sekiro)", 3)
	_sfx_preset_opt.add_item("Musical (Acoustic)", 4)
	_sfx_preset_opt.add_item("Heavy Rail", 2)
	_sfx_preset_opt.add_item("Kinetic Pulse", 1)
	_sfx_preset_opt.add_item("Classic", 0)
	_sfx_preset_opt.add_item("Custom (Mixed)", -1)

	_level_opt.clear()
	_level_opt.add_item("Area 1: Shadow Courtyard", 1)
	_level_opt.add_item("Area 2: Abyssal Vault", 2)
	_level_opt.add_item("Area 3: Crimson Sanctum", 3)
	_level_opt.add_item("Area 4: Phantom Mire", 4)
	_level_opt.add_item("Area 5: Throne (Wave 1)", 5)
	_level_opt.add_item("Area 5: Boss Malakor", 6)
	UITheme.style_button(_jump_btn, "primary")

	sync_from_state()


func _populate_music_tracks() -> void:
	_music_track_opt.clear()
	var tracks := [
		["Auto (Area / Boss)", "auto"],
		["Reactive Score (Am Acoustic)", "reactive_score"],
		["Shadow Protocol (Combat)", "combat"],
		["Crimson Circuit (Void)", "void_combat"],
		["Sovereign Boss Theme", "boss"],
		["Ronin Shamisen Protocol", "ronin_shamisen"],
		["Breakcore Overdrive", "breakcore_overdrive"],
		["Obsidian Cipher (Menu)", "menu"],
	]
	for idx in range(tracks.size()):
		_music_track_opt.add_item(tracks[idx][0], idx)
		_music_track_opt.set_item_metadata(idx, tracks[idx][1])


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
	_music_slider.set_value_no_signal(AudioManager.music_volume)
	_mute_check.set_pressed_no_signal(AudioManager.muted)
	_shake_check.set_pressed_no_signal(GameEvents.screen_shake_enabled)
	_tutorial_check.set_pressed_no_signal(GameEvents.tutorial_enabled)

	_layout_opt.select(clampi(GameEvents.hud_layout_preset, 0, 2))
	_ult_opt.select(clampi(GameEvents.ult_meter_style, 0, 1))
	_skin_opt.select(clampi(GameEvents.player_skin, 0, 3))
	_sync_enemy_skin_check.set_pressed_no_signal(GameEvents.sync_enemy_skins)
	_select_option_by_id(_arena_style_opt, GameEvents.arena_visual_style)
	_select_option_by_id(_boss_variant_opt, GameEvents.boss_variant)
	_dmg_num_check.set_pressed_no_signal(GameEvents.show_damage_numbers)
	_debug_cone_check.set_pressed_no_signal(GameEvents.show_debug_cones)

	_rifle_sfx_opt.select(clampi(AudioManager.sfx_rifle_variant, 0, 4))
	_melee_sfx_opt.select(clampi(AudioManager.sfx_melee_variant, 0, 4))
	_rift_sfx_opt.select(clampi(AudioManager.sfx_rift_variant, 0, 4))
	_dash_sfx_opt.select(clampi(AudioManager.sfx_dash_variant, 0, 4))
	_select_option_by_id(_sfx_preset_opt, AudioManager.get_unified_attack_sfx_variant())
	for i in range(_music_track_opt.item_count):
		if str(_music_track_opt.get_item_metadata(i)) == AudioManager.music_track_override:
			_music_track_opt.select(i)
			break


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
		_mute_check.button_pressed,
		_music_slider.value
	)
	_save_all_settings()


func _on_sfx_variant_selected(_idx: int, preview_cue: String) -> void:
	AudioManager.set_attack_sfx_variants(
		_rifle_sfx_opt.get_selected_id(),
		_melee_sfx_opt.get_selected_id(),
		_rift_sfx_opt.get_selected_id(),
		_dash_sfx_opt.get_selected_id()
	)
	_select_option_by_id(_sfx_preset_opt, AudioManager.get_unified_attack_sfx_variant())
	AudioManager.play_sfx(preview_cue, 0.03)
	_save_all_settings()


func _on_sfx_preset_selected(idx: int) -> void:
	var preset_id := _sfx_preset_opt.get_item_id(idx)
	if preset_id < 0:
		return
	AudioManager.set_all_attack_sfx_variant(preset_id)
	for sfx_opt in [_rifle_sfx_opt, _melee_sfx_opt, _rift_sfx_opt, _dash_sfx_opt]:
		_select_option_by_id(sfx_opt, preset_id)
	AudioManager.play_sfx("attack_throw", 0.03)
	_save_all_settings()


func _on_music_track_selected(idx: int) -> void:
	var track_id := str(_music_track_opt.get_item_metadata(idx))
	AudioManager.set_music_track_override(track_id, true)
	_save_all_settings()


func _on_dev_option_changed(_val: Variant = null) -> void:
	GameEvents.apply_settings({
		"hud_layout_preset": _layout_opt.get_selected_id(),
		"ult_meter_style": _ult_opt.get_selected_id(),
		"player_skin": _skin_opt.get_selected_id(),
		"sync_enemy_skins": _sync_enemy_skin_check.button_pressed,
		"arena_visual_style": _arena_style_opt.get_selected_id(),
		"boss_variant": _boss_variant_opt.get_selected_id(),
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
