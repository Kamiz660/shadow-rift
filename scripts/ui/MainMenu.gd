class_name MainMenu
extends CanvasLayer

## Asymmetric Cyber-Ninja Main Menu:
## Left-aligned title (with cyber-glitch shader) + Continue/New Run/Settings/Quit,
## Right-hand living Cyber-Ninja showcase (cursor-tracking + cyber-glitch on click),
## and compact always-visible bottom-right Controls & Skills card.

signal continue_requested()
signal new_run_requested()
signal settings_requested()
signal quit_requested()

const CYBER_GLITCH_SHADER := preload("res://assets/shaders/cyber_glitch.gdshader")

var _time: float = 0.0
var _glitch_burst: float = 0.0
var _logo_mat: ShaderMaterial = null
var _showcase_mat: ShaderMaterial = null
var _has_played: bool = false
var _launching: bool = false

@onready var _logo_vp_container: SubViewportContainer = $LeftColumn/LogoBox/LogoViewportContainer
@onready var _showcase_vp_container: SubViewportContainer = $ShowcaseViewportContainer
@onready var _ult_note: Label = $LeftColumn/UltCarryLabel
@onready var _continue_btn: Button = $LeftColumn/Buttons/ContinueButton
@onready var _new_run_btn: Button = $LeftColumn/Buttons/NewRunButton
@onready var _settings_btn: Button = $LeftColumn/Buttons/SettingsButton
@onready var _quit_btn: Button = $LeftColumn/Buttons/QuitButton
@onready var _controls_card: PanelContainer = $ControlsCard
@onready var _controls_grid: GridContainer = $ControlsCard/VBox/ControlsGrid


func _ready() -> void:
	_logo_mat = ShaderMaterial.new()
	_logo_mat.shader = CYBER_GLITCH_SHADER
	_logo_vp_container.material = _logo_mat

	_showcase_mat = ShaderMaterial.new()
	_showcase_mat.shader = CYBER_GLITCH_SHADER
	_showcase_vp_container.material = _showcase_mat

	_controls_card.add_theme_stylebox_override(
		"panel",
		UITheme.make_panel_style(Color("#243044"), 16.0, 12.0, 10, 1)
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
	_glitch_burst = maxf(0.0, _glitch_burst - delta * 2.8)
	if _logo_mat != null:
		_logo_mat.set_shader_parameter("time_sec", _time)
		_logo_mat.set_shader_parameter("glitch_amount", _glitch_burst)
	if _showcase_mat != null:
		_showcase_mat.set_shader_parameter("time_sec", _time)
		_showcase_mat.set_shader_parameter("glitch_amount", _glitch_burst)


func refresh_state(saved_ult: float, has_played: bool) -> void:
	_launching = false
	_has_played = has_played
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

	if _ult_note != null:
		if saved_ult > 0.5:
			_ult_note.text = "CARRIED ULT CHARGE  •  %d%% READY" % roundi(saved_ult)
			_ult_note.visible = true
		else:
			_ult_note.visible = false


func _style_menu_button(btn: Button, variant: String) -> void:
	var normal_bg := Color(0.08, 0.11, 0.18, 0.86)
	var hover_bg := Color(0.13, 0.18, 0.28, 0.94)
	var border := Color("#263248")
	var hover_border := Color("#475569")
	var txt := UITheme.TEXT_PRIMARY

	match variant:
		"primary":
			normal_bg = Color(0.08, 0.21, 0.30, 0.92)
			hover_bg = Color(0.11, 0.29, 0.40, 0.98)
			border = Color(0.22, 0.74, 0.97, 0.52)
			hover_border = Color(0.22, 0.74, 0.97, 0.9)
		"ghost":
			normal_bg = Color(0.05, 0.07, 0.12, 0.55)
			hover_bg = Color(0.10, 0.13, 0.21, 0.85)
			border = Color(0.20, 0.26, 0.36, 0.45)
			txt = UITheme.TEXT_SECONDARY
		"disabled":
			normal_bg = Color(0.05, 0.07, 0.11, 0.42)
			hover_bg = normal_bg
			border = Color(0.16, 0.2, 0.28, 0.35)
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
		["ESC", "Settings & Dev UI"],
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


func _on_button_hovered(btn: Button) -> void:
	if btn.disabled:
		return
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "position:x", 8.0, 0.1)


func _on_button_unhovered(btn: Button) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(btn, "position:x", 0.0, 0.12)


func _on_continue_pressed() -> void:
	if not _has_played or _launching:
		return
	_launching = true
	_trigger_cyber_glitch(0.95)
	GameEvents.emit_sfx("ui_click")
	var t := get_tree().create_timer(0.14)
	t.timeout.connect(func() -> void: continue_requested.emit())


func _on_new_run_pressed() -> void:
	if _launching:
		return
	_launching = true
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
