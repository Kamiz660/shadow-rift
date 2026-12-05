extends Node

## Minimal global signal bus + shared Dev/UI preference flags.
## Keeps combat, VFX, audio, and UI cleanly decoupled.

@warning_ignore("unused_signal")
signal vfx_requested(effect_name: String, world_pos: Vector2, params: Dictionary)
@warning_ignore("unused_signal")
signal sfx_requested(sfx_name: String, pitch_variance: float)
@warning_ignore("unused_signal")
signal screen_shake_requested(intensity: float, duration: float)

@warning_ignore("unused_signal")
signal damage_dealt(target: Node, amount: float, is_backstab: bool, is_mark_pop: bool, hit_pos: Vector2)
@warning_ignore("unused_signal")
signal enemy_killed(enemy: Node, world_pos: Vector2)

@warning_ignore("unused_signal")
signal player_damaged(new_hp: float, max_hp: float)
@warning_ignore("unused_signal")
signal player_healed(new_hp: float, max_hp: float)
@warning_ignore("unused_signal")
signal player_died()
@warning_ignore("unused_signal")
signal ult_charge_changed(charge: float, max_charge: float, active: bool)
@warning_ignore("unused_signal")
signal gold_changed(gold: int)

@warning_ignore("unused_signal")
signal mark_applied(target_id: int, duration: float)
@warning_ignore("unused_signal")
signal mark_popped(target_id: int, world_pos: Vector2)
@warning_ignore("unused_signal")
signal mark_expired(target_id: int)

@warning_ignore("unused_signal")
signal area_started(area_index: int, theme: Dictionary)
@warning_ignore("unused_signal")
signal menu_theme_preview_requested(area_index: int)
@warning_ignore("unused_signal")
signal wave_started(area_index: int, wave_index: int, total_waves: int)
@warning_ignore("unused_signal")
signal area_cleared(area_index: int)
@warning_ignore("unused_signal")
signal boss_spawned(boss: Node, boss_name: String)
@warning_ignore("unused_signal")
signal upgrade_chosen(upgrade: Resource)
@warning_ignore("unused_signal")
signal run_state_changed(state_name: String)
@warning_ignore("unused_signal")
signal tutorial_step_changed(active: bool, step_idx: int, total_steps: int, title: String, instruction: String)
@warning_ignore("unused_signal")
signal dev_settings_changed()
@warning_ignore("unused_signal")
signal dash_empower_changed(active: bool, remaining: float, duration: float)
@warning_ignore("unused_signal")
signal player_shot_fired(kind: String)
@warning_ignore("unused_signal")
signal player_shot_landed(kind: String)
@warning_ignore("unused_signal")
signal dash_reset_triggered()
@warning_ignore("unused_signal")
signal dash_trail_updated(dash_id: int, end_pos: Vector2, is_reset: bool, chain: int, finished: bool)
@warning_ignore("unused_signal")
signal ammo_changed(current: int, max_ammo: int)
@warning_ignore("unused_signal")
signal debug_jump_requested(area_index: int, start_boss: bool)
@warning_ignore("unused_signal")
signal musical_cue_triggered(cue_name: String, meta: Dictionary)

var hud_layout_preset: int = GameConfig.HudLayoutPreset.CLASSIC_BOTTOM_CENTER
var ult_meter_style: int = GameConfig.UltMeterStyle.FLASHY_REACTOR_BAR
var arena_visual_style: int = GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN
var player_skin: int = GameConfig.PlayerSkin.CYBER_NINJA
var sync_enemy_skins: bool = false
var boss_variant: int = GameConfig.BossVariant.COMBINED_REGENT
var combat_music_mode: int = GameConfig.CombatMusicMode.OFF
var show_damage_numbers: bool = false
var show_debug_cones: bool = false
var screen_shake_enabled: bool = true
var tutorial_enabled: bool = true
var debug_start_area: int = 1
var debug_start_boss: bool = false


func emit_vfx(effect_name: String, world_pos: Vector2, params: Dictionary = {}) -> void:
	vfx_requested.emit(effect_name, world_pos, params)


func emit_sfx(sfx_name: String, pitch_variance: float = 0.06) -> void:
	sfx_requested.emit(sfx_name, pitch_variance)


func emit_musical_cue(cue_name: String, meta: Dictionary = {}) -> void:
	musical_cue_triggered.emit(cue_name, meta)


func emit_shake(intensity: float, duration: float = 0.14) -> void:
	if screen_shake_enabled:
		screen_shake_requested.emit(intensity, duration)


func apply_settings(settings: Dictionary) -> void:
	hud_layout_preset = int(settings.get("hud_layout_preset", hud_layout_preset))
	ult_meter_style = int(settings.get("ult_meter_style", ult_meter_style))
	arena_visual_style = int(settings.get("arena_visual_style", arena_visual_style))
	player_skin = int(settings.get("player_skin", player_skin))
	sync_enemy_skins = bool(settings.get("sync_enemy_skins", sync_enemy_skins))
	boss_variant = int(settings.get("boss_variant", boss_variant))
	combat_music_mode = int(settings.get("combat_music_mode", combat_music_mode))
	show_damage_numbers = bool(settings.get("show_damage_numbers", show_damage_numbers))
	show_debug_cones = bool(settings.get("show_debug_cones", show_debug_cones))
	screen_shake_enabled = bool(settings.get("screen_shake_enabled", screen_shake_enabled))
	tutorial_enabled = bool(settings.get("tutorial_enabled", tutorial_enabled))
	dev_settings_changed.emit()


func export_settings() -> Dictionary:
	return {
		"hud_layout_preset": hud_layout_preset,
		"ult_meter_style": ult_meter_style,
		"arena_visual_style": arena_visual_style,
		"player_skin": player_skin,
		"sync_enemy_skins": sync_enemy_skins,
		"boss_variant": boss_variant,
		"combat_music_mode": combat_music_mode,
		"show_damage_numbers": show_damage_numbers,
		"show_debug_cones": show_debug_cones,
		"screen_shake_enabled": screen_shake_enabled,
		"tutorial_enabled": tutorial_enabled,
	}
