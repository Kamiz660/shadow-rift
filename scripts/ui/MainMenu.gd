class_name MainMenu
extends CanvasLayer

## Asymmetric Cyber-Ninja Main Menu:
## - Krillion-inspired italic arcade title with two-layer timed glitch + clean divider
## - Wide-spaced CyberGlitchButton stack (hover slice + scattered pixel dash bursts)
## - Bottom-left Cyber-Blue glitch skull emblem
## - Full-background interactive shooting from the right-hand Cyber-Ninja showcase
## - Smooth 7-second cycling across all 5 in-game Arena map themes

signal continue_requested()
signal new_run_requested()
signal settings_requested()
signal quit_requested()

const CYBER_GLITCH_SHADER := preload("res://assets/shaders/cyber_glitch.gdshader")
const MAP_CYCLE_INTERVAL_SEC := 7.0

var _time: float = 0.0
var _glitch_burst: float = 0.0
var _showcase_mat: ShaderMaterial = null
var _has_played: bool = false
var _launching: bool = false
var _settings_open: bool = false

var _map_cycle_timer: float = 0.0
var _preview_area: int = 1

@onready var _title_logo: ArcadeTitleLogo = $LeftColumn/TitleLogo
@onready var _skull_logo: MenuSkullLogo = $SkullLogo
@onready var _showcase_vp_container: SubViewportContainer = $ShowcaseViewportContainer
@onready var _menu_showcase: MenuShowcase = $ShowcaseViewportContainer/ShowcaseViewport/MenuShowcase
@onready var _continue_btn: Button = $LeftColumn/Buttons/ContinueButton
@onready var _new_run_btn: Button = $LeftColumn/Buttons/NewRunButton
@onready var _settings_btn: Button = $LeftColumn/Buttons/SettingsButton
@onready var _quit_btn: Button = $LeftColumn/Buttons/QuitButton
@onready var _debug_panel: PanelContainer = $DebugStartPanel
@onready var _arena_style_quick: OptionButton = $DebugStartPanel/Row/ArenaStyleQuick
@onready var _area_quick: OptionButton = $DebugStartPanel/Row/AreaQuick
@onready var _controls_card: PanelContainer = $ControlsCard
@onready var _controls_grid: GridContainer = $ControlsCard/VBox/ControlsGrid


func _ready() -> void:
	_showcase_mat = ShaderMaterial.new()
	_showcase_mat.shader = CYBER_GLITCH_SHADER
	_showcase_vp_container.material = _showcase_mat

	_debug_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_debug_panel.add_theme_stylebox_override(
		"panel",
		UITheme.make_panel_style(Color("#1e3a5f"), 12.0, 7.0, 8, 1)
	)
	_populate_quick_debug_options()

	_controls_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_controls_card.add_theme_stylebox_override(
		"panel",
		UITheme.make_panel_style(Color("#1e3a5f"), 16.0, 12.0, 10, 1)
	)
	_populate_controls()

	for btn in [_continue_btn, _new_run_btn, _settings_btn, _quit_btn]:
		btn.mouse_entered.connect(_on_button_hovered.bind(btn))
		btn.mouse_exited.connect(_on_button_unhovered.bind(btn))

	refresh_state(SaveSystem.load_ult_charge(), SaveSystem.load_has_played())


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	_glitch_burst = maxf(0.0, _glitch_burst - delta * 3.0)
	if _showcase_mat != null:
		_showcase_mat.set_shader_parameter("time_sec", _time)
		_showcase_mat.set_shader_parameter("glitch_amount", _glitch_burst)

	if _menu_showcase != null and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_menu_showcase.set_firing_held(false)

	if not _settings_open and not _launching:
		_map_cycle_timer += delta
		if _map_cycle_timer >= MAP_CYCLE_INTERVAL_SEC:
			_map_cycle_timer = 0.0
			_preview_area = (_preview_area % GameConfig.TOTAL_AREAS) + 1
			GameEvents.menu_theme_preview_requested.emit(_preview_area)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _settings_open or _launching or _menu_showcase == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_menu_showcase.set_firing_held(mb.pressed, mb.position)
			get_viewport().set_input_as_handled()


func set_settings_open(open: bool) -> void:
	_settings_open = open
	if open and _menu_showcase != null:
		_menu_showcase.set_firing_held(false)


func refresh_state(_saved_ult: float, has_played: bool) -> void:
	_launching = false
	_settings_open = false
	_has_played = has_played
	_map_cycle_timer = 0.0
	_preview_area = 1
	GameEvents.menu_theme_preview_requested.emit(1)
	if _menu_showcase != null:
		_menu_showcase.set_firing_held(false)

	_continue_btn.disabled = not has_played
	if has_played:
		_continue_btn.text = "Continue"
		_style_menu_button(_continue_btn, "primary")
		_style_menu_button(_new_run_btn, "secondary")
	else:
		_continue_btn.text = "Continue  (Play once first)"
		_style_menu_button(_continue_btn, "disabled")
		_style_menu_button(_new_run_btn, "primary")

	_style_menu_button(_settings_btn, "secondary")
	_style_menu_button(_quit_btn, "ghost")
	_sync_quick_debug_options()


func _populate_quick_debug_options() -> void:
	_arena_style_quick.clear()
	_arena_style_quick.add_item("Style A: Cyber-Obsidian", GameConfig.ArenaVisualStyle.STYLE_A_CYBER_OBSIDIAN)
	_arena_style_quick.add_item("Auto (Obsidian -> Void)", GameConfig.ArenaVisualStyle.AUTO_BY_AREA)
	_arena_style_quick.add_item("Style B: Reactive Void", GameConfig.ArenaVisualStyle.STYLE_B_REACTIVE_VOID)

	_area_quick.clear()
	_area_quick.add_item("Area 1: Courtyard", 1)
	_area_quick.add_item("Area 2: Vault", 2)
	_area_quick.add_item("Area 3: Sanctum", 3)
	_area_quick.add_item("Area 4: Mire", 4)
	_area_quick.add_item("Area 5: Throne", 5)
	_area_quick.add_item("Area 5: Boss Malakor", 6)


func _sync_quick_debug_options() -> void:
	if _arena_style_quick == null or _area_quick == null:
		return
	for idx in range(_arena_style_quick.item_count):
		if _arena_style_quick.get_item_id(idx) == GameEvents.arena_visual_style:
			_arena_style_quick.select(idx)
			break
	var desired_area_id := 6 if (GameEvents.debug_start_boss and GameEvents.debug_start_area == 5) else clampi(GameEvents.debug_start_area, 1, GameConfig.TOTAL_AREAS)
	for idx in range(_area_quick.item_count):
		if _area_quick.get_item_id(idx) == desired_area_id:
			_area_quick.select(idx)
			break


func _on_quick_debug_changed(_idx: int = 0) -> void:
	var style_id := _arena_style_quick.get_selected_id()
	var area_id := _area_quick.get_selected_id()
	GameEvents.arena_visual_style = style_id
	GameEvents.debug_start_area = 5 if area_id == 6 else clampi(area_id, 1, GameConfig.TOTAL_AREAS)
	GameEvents.debug_start_boss = (area_id == 6)
	GameEvents.dev_settings_changed.emit()

	_map_cycle_timer = 0.0
	_preview_area = GameEvents.debug_start_area
	GameEvents.menu_theme_preview_requested.emit(_preview_area)
	var data := GameEvents.export_settings()
	var audio := AudioManager.export_audio_settings()
	for k in audio.keys():
		data[k] = audio[k]
	SaveSystem.save_settings(data)


func _style_menu_button(btn: Button, variant: String) -> void:
	var normal_bg := Color(0.04, 0.08, 0.16, 0.88)
	var hover_bg := Color(0.08, 0.14, 0.28, 0.96)
	var border := Color("#1e3150")
	var hover_border := Color("#38bdf8")
	var txt := UITheme.TEXT_PRIMARY

	match variant:
		"primary":
			normal_bg = Color(0.05, 0.16, 0.28, 0.94)
			hover_bg = Color(0.08, 0.24, 0.39, 0.98)
			border = Color(0.0, 0.85, 1.0, 0.65)
			hover_border = Color(0.0, 0.92, 1.0, 0.95)
		"ghost":
			normal_bg = Color(0.03, 0.06, 0.12, 0.62)
			hover_bg = Color(0.09, 0.11, 0.21, 0.88)
			border = Color(0.24, 0.28, 0.42, 0.48)
			hover_border = Color(0.98, 0.20, 0.46, 0.65)
			txt = UITheme.TEXT_SECONDARY
		"disabled":
			normal_bg = Color(0.03, 0.05, 0.10, 0.46)
			hover_bg = normal_bg
			border = Color(0.14, 0.18, 0.28, 0.35)
			hover_border = border
			txt = UITheme.TEXT_MUTED

	for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(6)
		st.set_border_width_all(1)
		st.border_width_left = 3
		st.content_margin_left = 18
		st.content_margin_right = 16
		st.content_margin_top = 11
		st.content_margin_bottom = 11
		if state_name == "normal" or state_name == "disabled":
			st.bg_color = normal_bg
			st.border_color = border
		else:
			st.bg_color = hover_bg
			st.border_color = hover_border
		btn.add_theme_stylebox_override(state_name, st)

	btn.add_theme_color_override("font_color", txt)
	btn.add_theme_color_override("font_hover_color", UITheme.TEXT_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", UITheme.TEXT_MUTED)
	btn.add_theme_font_size_override("font_size", 15)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if variant == "disabled" else Control.CURSOR_POINTING_HAND


func _populate_controls() -> void:
	for child in _controls_grid.get_children():
		child.queue_free()
	var items := [
		["WASD", "Move"],
		["LMB", "Attack / Backstab"],
		["Q", "Rift Dagger (Blink)"],
		["E", "Hunter Dagger (x2)"],
		["SPC", "Shadow Dash (Reset)"],
		["R", "Blade Storm Ult"],
	]
	for pair in items:
		var k := Label.new()
		k.text = pair[0]
		k.custom_minimum_size = Vector2(48, 0)
		k.add_theme_font_size_override("font_size", 11)
		k.add_theme_color_override("font_color", Color("#7dd3fc"))

		var v := Label.new()
		v.text = pair[1]
		v.custom_minimum_size = Vector2(138, 0)
		v.add_theme_font_size_override("font_size", 11)
		v.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)

		_controls_grid.add_child(k)
		_controls_grid.add_child(v)


func _trigger_cyber_glitch(amount: float = 0.85) -> void:
	_glitch_burst = maxf(_glitch_burst, amount)
	if _title_logo != null:
		_title_logo.trigger_glitch(0.22)
	if _skull_logo != null:
		_skull_logo.trigger_glitch(0.22)


func _on_button_hovered(btn: Button) -> void:
	if _menu_showcase != null:
		_menu_showcase.set_firing_held(false)
	if btn.disabled:
		return
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "position:x", 10.0, 0.1)


func _on_button_unhovered(btn: Button) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "position:x", 0.0, 0.12)


func _on_continue_pressed() -> void:
	if not _has_played or _launching:
		return
	_launching = true
	if _menu_showcase != null:
		_menu_showcase.set_firing_held(false)
	_trigger_cyber_glitch(0.95)
	GameEvents.emit_sfx("ui_click")
	var t := get_tree().create_timer(0.14)
	t.timeout.connect(func() -> void: continue_requested.emit())


func _on_new_run_pressed() -> void:
	if _launching:
		return
	_launching = true
	if _menu_showcase != null:
		_menu_showcase.set_firing_held(false)
	_trigger_cyber_glitch(0.95)
	GameEvents.emit_sfx("ui_click")
	var t := get_tree().create_timer(0.14)
	t.timeout.connect(func() -> void: new_run_requested.emit())


func _on_settings_pressed() -> void:
	_trigger_cyber_glitch(0.7)
	GameEvents.emit_sfx("ui_click")
	settings_requested.emit()


func _on_quit_pressed() -> void:
	_trigger_cyber_glitch(0.75)
	GameEvents.emit_sfx("ui_click")
	quit_requested.emit()
