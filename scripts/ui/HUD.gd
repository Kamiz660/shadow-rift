class_name HUD
extends CanvasLayer

## Roguelike HUD: sleek bottom-center HP bar above the 4 skill slots,
## liquid-filling Ult icon, cooldown desaturate/blur shader, hover tooltips,
## skill-ready flash/chime, danger vignette, and top-center Boss Health Bar.

const ICON_SHADER := preload("res://assets/shaders/ability_icon.gdshader")
const LIQUID_SHADER := preload("res://assets/shaders/liquid_fill.gdshader")
const VIGNETTE_SHADER := preload("res://assets/shaders/danger_vignette.gdshader")

const SKILL_TOOLTIPS := [
	{"title": "Skill 1 — Rift Blade [Q]", "desc": "Fast throw slowing into a dropped blade with AoE ring. Press [Q] to blink+slide grab, or walk over AoE for 40% CD refund."},
	{"title": "Skill 2 — Hunter Harpoon [E]", "desc": "Holds 2 charges. Hurls a barbed penetrating javelin that skewers all foes in a line & Marks them (+40% vs Marked)."},
	{"title": "Skill 3 — Shadow Dash [SPACE]", "desc": "Clean dash line with i-frames. Dashing foes empowers next hit & reloads +3 Bullets (full 6 + Dash reset on Marked pop!)."},
	{"title": "Ult — Blade Storm [R]", "desc": "Fills via hits, kills & Mark pops (carries over death). AoE spinning blades + unlimited Dashes!"},
]

var _ability_manager: AbilityManager = null
var _ult_charge: float = 0.0
var _ult_max: float = 100.0
var _ult_active: bool = false
var _pulse: float = 0.0
var _slot_controls: Array[Dictionary] = []
var _prev_available: Array[bool] = [true, true, true, false]
var _ready_flash: Array[float] = [0.0, 0.0, 0.0, 0.0]

var _hp_ratio: float = 1.0
var _hp_trail_ratio: float = 1.0
var _hp_trail_hold: float = 0.0
var _hp_bar_flash: float = 0.0
var _hp_fill_style: StyleBoxFlat = null
var _vitals_panel_style: StyleBoxFlat = null
var _hp_trail_rect: ColorRect = null
var _damage_vignette_flash: float = 0.0
var _vignette_mat: ShaderMaterial = null
var _ult_liquid_mat: ShaderMaterial = null
var _ult_liquid_rect: ColorRect = null

var _boss_ref: WeakRef = null
var _boss_fill_style: StyleBoxFlat = null
var _empower_badge: PanelContainer = null
var _empower_label: Label = null
var _ammo_panel: PanelContainer = null
var _ammo_strip: _BulletMagazineDisplay = null
var _ammo_label: Label = null
var _ammo_cur: int = 6
var _ammo_max: int = 6

@onready var _danger_vignette: ColorRect = $Root/DangerVignette
@onready var _area_panel: PanelContainer = $Root/AreaPanel
@onready var _area_label: Label = $Root/AreaPanel/AreaLabel
@onready var _boss_panel: PanelContainer = $Root/BossPanel
@onready var _boss_name_lbl: Label = $Root/BossPanel/VBox/BossName
@onready var _boss_bar: ProgressBar = $Root/BossPanel/VBox/BossHPBar
@onready var _vitals_panel: PanelContainer = $Root/VitalsPanel
@onready var _hp_bar: ProgressBar = $Root/VitalsPanel/VBox/HPBar
@onready var _hp_label: Label = $Root/VitalsPanel/VBox/HPRow/HPValue
@onready var _gold_label: Label = $Root/VitalsPanel/VBox/HPRow/GoldValue
@onready var _skill_bar: HBoxContainer = $Root/SkillBar
@onready var _tooltip_panel: PanelContainer = $Root/SkillTooltip
@onready var _tooltip_title: Label = $Root/SkillTooltip/VBox/TooltipTitle
@onready var _tooltip_desc: Label = $Root/SkillTooltip/VBox/TooltipDesc
@onready var _hint_label: Label = $Root/HintLabel


func _ready() -> void:
	_vitals_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BORDER_SUBTLE, 12.0, 7.0, 9, 1))
	_vitals_panel_style = _vitals_panel.get_theme_stylebox("panel") as StyleBoxFlat
	_area_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BORDER_SUBTLE, 14.0, 6.0, 8, 1))
	_boss_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.95, 0.3, 0.4, 0.55), 16.0, 8.0, 8, 1))
	_tooltip_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BORDER_FOCUS, 12.0, 8.0, 8, 1))

	UITheme.style_progress_bar(_hp_bar, Color("#22c55e"))
	_hp_fill_style = _hp_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_hp_trail_rect = ColorRect.new()
	_hp_trail_rect.name = "HpDamageTrail"
	_hp_trail_rect.color = Color("#fff1f2")
	_hp_trail_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_trail_rect.visible = false
	_hp_bar.add_child(_hp_trail_rect)
	UITheme.style_progress_bar(_boss_bar, Color("#e11d48"), Color("#120912"))
	_boss_fill_style = _boss_bar.get_theme_stylebox("fill") as StyleBoxFlat

	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = VIGNETTE_SHADER
	_danger_vignette.material = _vignette_mat

	_boss_panel.hide()
	_tooltip_panel.hide()
	_build_skill_slots()
	_build_empower_badge()
	_build_ammo_panel()

	if not GameEvents.player_damaged.is_connected(_on_player_damaged):
		GameEvents.player_damaged.connect(_on_player_damaged)
	if not GameEvents.player_healed.is_connected(_on_hp_changed):
		GameEvents.player_healed.connect(_on_hp_changed)
	if not GameEvents.ult_charge_changed.is_connected(_on_ult_changed):
		GameEvents.ult_charge_changed.connect(_on_ult_changed)
	if not GameEvents.gold_changed.is_connected(_on_gold_changed):
		GameEvents.gold_changed.connect(_on_gold_changed)
	if not GameEvents.wave_started.is_connected(_on_wave_started):
		GameEvents.wave_started.connect(_on_wave_started)
	if not GameEvents.boss_spawned.is_connected(_on_boss_spawned):
		GameEvents.boss_spawned.connect(_on_boss_spawned)
	if not GameEvents.area_started.is_connected(_on_area_started):
		GameEvents.area_started.connect(_on_area_started)
	if not GameEvents.tutorial_step_changed.is_connected(_on_tutorial_step_changed):
		GameEvents.tutorial_step_changed.connect(_on_tutorial_step_changed)
	if not GameEvents.dev_settings_changed.is_connected(_apply_dev_ui_settings):
		GameEvents.dev_settings_changed.connect(_apply_dev_ui_settings)
	if not GameEvents.dash_empower_changed.is_connected(_on_dash_empower_changed):
		GameEvents.dash_empower_changed.connect(_on_dash_empower_changed)
	if not GameEvents.ammo_changed.is_connected(_on_ammo_changed):
		GameEvents.ammo_changed.connect(_on_ammo_changed)
	_apply_dev_ui_settings()


func bind_ability_manager(mgr: AbilityManager) -> void:
	_ability_manager = mgr


func _process(delta: float) -> void:
	_pulse += delta
	_update_vignette(delta)
	_update_hp_bar_fx(delta)
	_update_boss_bar()
	if visible and _ability_manager != null:
		_refresh_skill_slots(delta)


func _build_skill_slots() -> void:
	for child in _skill_bar.get_children():
		child.queue_free()
	_slot_controls.clear()

	var defs := [
		{"key": "Q", "name": "Rift", "color": Color("#38bdf8")},
		{"key": "E", "name": "Hunter", "color": Color("#a855f7")},
		{"key": "SPC", "name": "Dash", "color": Color("#67e8f9")},
		{"key": "R", "name": "Storm", "color": Color("#eab308")},
	]
	for idx in range(defs.size()):
		var d: Dictionary = defs[idx]
		var col: Color = d["color"]

		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(76, 82)
		panel.mouse_filter = Control.MOUSE_FILTER_PASS
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#0b1020ee")
		style.border_color = col
		style.set_border_width_all(2)
		style.set_corner_radius_all(9)
		panel.add_theme_stylebox_override("panel", style)
		panel.mouse_entered.connect(_on_slot_hovered.bind(idx, panel))
		panel.mouse_exited.connect(_on_slot_unhovered)

		var overlay := Control.new()
		overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(overlay)

		var liquid_rect: ColorRect = null
		if idx == 3:
			liquid_rect = ColorRect.new()
			liquid_rect.position = Vector2(2, 2)
			liquid_rect.size = Vector2(72, 78)
			liquid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_ult_liquid_mat = ShaderMaterial.new()
			_ult_liquid_mat.shader = LIQUID_SHADER
			liquid_rect.material = _ult_liquid_mat
			_ult_liquid_rect = liquid_rect
			overlay.add_child(liquid_rect)

		var vp_container := SubViewportContainer.new()
		vp_container.position = Vector2(2, 2)
		vp_container.size = Vector2(72, 78)
		vp_container.stretch = true
		vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = ICON_SHADER
		vp_container.material = mat
		overlay.add_child(vp_container)

		var vp := SubViewport.new()
		vp.size = Vector2i(72, 78)
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
		vp_container.add_child(vp)

		var icon_draw := Control.new()
		icon_draw.position = Vector2(36, 36)
		icon_draw.draw.connect(_draw_slot_icon.bind(icon_draw, idx, col))
		vp.add_child(icon_draw)

		var cd_shade := ColorRect.new()
		cd_shade.color = Color(0.03, 0.04, 0.08, 0.52)
		cd_shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		cd_shade.visible = false
		cd_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(cd_shade)

		var recharge_bar := ColorRect.new()
		recharge_bar.color = col
		recharge_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		recharge_bar.offset_top = -3.0
		recharge_bar.offset_bottom = 0.0
		recharge_bar.visible = false
		recharge_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(recharge_bar)

		var ready_pip := ColorRect.new()
		ready_pip.color = col
		ready_pip.position = Vector2(62, 6)
		ready_pip.size = Vector2(6, 6)
		ready_pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.add_child(ready_pip)

		var key_lbl := Label.new()
		key_lbl.text = d["key"]
		key_lbl.position = Vector2(6, 4)
		key_lbl.add_theme_font_size_override("font_size", 11)
		key_lbl.add_theme_color_override("font_color", col)
		overlay.add_child(key_lbl)

		var name_lbl := Label.new()
		name_lbl.text = d["name"]
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		name_lbl.offset_top = -20
		name_lbl.add_theme_font_size_override("font_size", 11)
		name_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
		overlay.add_child(name_lbl)

		var cd_lbl := Label.new()
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		cd_lbl.offset_top = -4
		cd_lbl.add_theme_font_size_override("font_size", 20)
		cd_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		cd_lbl.add_theme_color_override("font_outline_color", Color("#020617"))
		cd_lbl.add_theme_constant_override("outline_size", 4)
		overlay.add_child(cd_lbl)

		var charge_lbl := Label.new()
		charge_lbl.position = Vector2(46, 4)
		charge_lbl.add_theme_font_size_override("font_size", 12)
		charge_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
		overlay.add_child(charge_lbl)

		_skill_bar.add_child(panel)
		_slot_controls.append({
			"panel": panel,
			"style": style,
			"base_color": col,
			"shader_mat": mat,
			"cd_shade": cd_shade,
			"recharge_bar": recharge_bar,
			"ready_pip": ready_pip,
			"key_lbl": key_lbl,
			"name_lbl": name_lbl,
			"cd_lbl": cd_lbl,
			"charge_lbl": charge_lbl,
		})


func _draw_slot_icon(ctrl: Control, idx: int, col: Color) -> void:
	match idx:
		0:
			ctrl.draw_circle(Vector2.ZERO, 17.0, Color(col, 0.14))
			ctrl.draw_line(Vector2(-11, 10), Vector2(11, -10), col, 3.2)
			ctrl.draw_line(Vector2(4, -10), Vector2(11, -10), Color.WHITE, 2.2)
			ctrl.draw_arc(Vector2.ZERO, 14.0, 0.3, PI * 1.45, 20, Color(col, 0.8), 1.8)
		1:
			ctrl.draw_circle(Vector2.ZERO, 17.0, Color(col, 0.14))
			# Barbed Cyber-Harpoon icon
			ctrl.draw_line(Vector2(-15, 11), Vector2(13, -11), Color.WHITE, 2.6)
			var barb := PackedVector2Array([
				Vector2(15, -13),
				Vector2(2, -12),
				Vector2(6, -6),
				Vector2(12, -2),
			])
			ctrl.draw_colored_polygon(barb, col)
			ctrl.draw_line(Vector2(-15, 7), Vector2(-10, 12), Color("#38bdf8"), 2.2)
		2:
			ctrl.draw_circle(Vector2.ZERO, 17.0, Color(col, 0.14))
			var pts := PackedVector2Array([Vector2(14, 0), Vector2(-5, -10), Vector2(-1, 0), Vector2(-5, 10)])
			ctrl.draw_colored_polygon(pts, col)
			ctrl.draw_line(Vector2(-15, -5), Vector2(-6, -5), Color.WHITE, 2.2)
			ctrl.draw_line(Vector2(-17, 5), Vector2(-6, 5), Color.WHITE, 2.2)
		3:
			ctrl.draw_circle(Vector2.ZERO, 17.0, Color(col, 0.16))
			ctrl.draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 24, col, 2.6)
			ctrl.draw_line(Vector2(-10, -10), Vector2(10, 10), Color.WHITE, 2.6)
			ctrl.draw_line(Vector2(-10, 10), Vector2(10, -10), Color.WHITE, 2.6)


func _set_slot_shader(ui: Dictionary, unavailable: bool) -> void:
	var mat: ShaderMaterial = ui["shader_mat"]
	if unavailable:
		mat.set_shader_parameter("desaturate", 0.92)
		mat.set_shader_parameter("blur_radius", 1.9)
		mat.set_shader_parameter("dim_amount", 0.38)
	else:
		mat.set_shader_parameter("desaturate", 0.0)
		mat.set_shader_parameter("blur_radius", 0.0)
		mat.set_shader_parameter("dim_amount", 0.0)


func _refresh_skill_slots(delta: float) -> void:
	var slots := _ability_manager.get_hud_slots()
	for i in range(mini(slots.size(), _slot_controls.size())):
		var info: Dictionary = slots[i]
		var ui: Dictionary = _slot_controls[i]
		var style: StyleBoxFlat = ui["style"]
		var cd_shade: ColorRect = ui["cd_shade"]
		var recharge_bar: ColorRect = ui["recharge_bar"]
		var ready_pip: ColorRect = ui["ready_pip"]
		var cd_lbl: Label = ui["cd_lbl"]
		var charge_lbl: Label = ui["charge_lbl"]
		var key_lbl: Label = ui["key_lbl"]
		var name_lbl: Label = ui["name_lbl"]
		var base_col: Color = ui["base_color"]

		var charges := int(info.get("charges", 1))
		var max_charges := int(info.get("max_charges", 1))
		var rem := float(info.get("cooldown_remaining", 0.0))
		var ratio := float(info.get("cooldown_ratio", 0.0))
		var free_cast := bool(info.get("free_cast", false))
		var special := bool(info.get("special_active", false))

		var now_available := charges > 0 or free_cast or special
		if i == 3:
			now_available = bool(info.get("ult_ready", false)) or special

		if now_available and not _prev_available[i]:
			_ready_flash[i] = 0.35
			GameEvents.emit_sfx("skill_ready", 0.04)
		_prev_available[i] = now_available
		_ready_flash[i] = maxf(0.0, _ready_flash[i] - delta)
		var flash_t := clampf(_ready_flash[i] / 0.35, 0.0, 1.0)

		charge_lbl.text = "x%d" % charges if max_charges > 1 else ""

		if i == 3:
			recharge_bar.visible = false
			cd_shade.visible = false
			var ult_ready := bool(info.get("ult_ready", false))
			var pct := clampf(_ult_charge / maxf(1.0, _ult_max), 0.0, 1.0)
			if _ult_liquid_mat != null:
				_ult_liquid_mat.set_shader_parameter("time_sec", _pulse)
			if special:
				var storm_dur := maxf(0.1, _ability_manager.balance.blade_storm_duration)
				var active_pct := clampf(float(info.get("active_remaining", 0.0)) / storm_dur, 0.0, 1.0)
				if _ult_liquid_mat != null:
					_ult_liquid_mat.set_shader_parameter("fill_ratio", active_pct)
					_ult_liquid_mat.set_shader_parameter("liquid_color", Color(0.95, 0.72, 0.16, 0.55))
					_ult_liquid_mat.set_shader_parameter("foam_color", Color(0.5, 0.95, 1.0, 0.95))
				_set_slot_shader(ui, false)
				ready_pip.visible = true
				ready_pip.color = Color("#fef08a")
				cd_lbl.add_theme_font_size_override("font_size", 19)
				cd_lbl.text = "%.1f" % float(info.get("active_remaining", 0.0))
				cd_lbl.add_theme_color_override("font_color", Color("#fef08a"))
				style.border_color = Color("#fef08a")
				style.bg_color = Color("#181308ee")
				key_lbl.add_theme_color_override("font_color", Color("#fef08a"))
				name_lbl.add_theme_color_override("font_color", Color("#fef08a"))
			elif ult_ready:
				if _ult_liquid_mat != null:
					_ult_liquid_mat.set_shader_parameter("fill_ratio", 1.0)
					_ult_liquid_mat.set_shader_parameter("liquid_color", Color(0.92, 0.7, 0.2, 0.42))
					_ult_liquid_mat.set_shader_parameter("foam_color", Color(1.0, 0.94, 0.65, 0.9))
				_set_slot_shader(ui, false)
				ready_pip.visible = true
				var glow := Color("#eab308").lerp(Color.WHITE, 0.3 + 0.3 * sin(_pulse * 7.0) + flash_t * 0.4)
				ready_pip.color = glow
				cd_lbl.text = ""
				style.border_color = glow
				style.bg_color = Color("#141008ee")
				key_lbl.add_theme_color_override("font_color", Color("#fcd34d"))
				name_lbl.add_theme_color_override("font_color", Color("#fef3c7"))
			else:
				if _ult_liquid_mat != null:
					_ult_liquid_mat.set_shader_parameter("fill_ratio", pct)
					_ult_liquid_mat.set_shader_parameter("liquid_color", Color(0.55, 0.36, 0.96, 0.48))
					_ult_liquid_mat.set_shader_parameter("foam_color", Color(0.84, 0.72, 1.0, 0.85))
				_set_slot_shader(ui, true)
				ready_pip.visible = false
				cd_lbl.add_theme_font_size_override("font_size", 17)
				cd_lbl.text = "%d%%" % roundi(pct * 100.0)
				cd_lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
				style.border_color = Color("#2a364d")
				style.bg_color = Color("#070a12ee")
				key_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
				name_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
			continue

		if free_cast:
			_set_slot_shader(ui, false)
			cd_shade.visible = false
			recharge_bar.visible = false
			ready_pip.visible = true
			ready_pip.color = Color("#fbbf24")
			cd_lbl.text = "FREE"
			cd_lbl.add_theme_font_size_override("font_size", 13)
			cd_lbl.add_theme_color_override("font_color", Color("#fef08a"))
			style.border_color = Color("#eab308")
			style.bg_color = Color("#1a1408ee")
			key_lbl.add_theme_color_override("font_color", Color("#fcd34d"))
			name_lbl.add_theme_color_override("font_color", Color("#fef3c7"))
		elif special:
			_set_slot_shader(ui, false)
			cd_shade.visible = false
			recharge_bar.visible = false
			ready_pip.visible = true
			ready_pip.color = Color.WHITE
			cd_lbl.text = "BLINK"
			cd_lbl.add_theme_font_size_override("font_size", 13)
			cd_lbl.add_theme_color_override("font_color", Color("#67e8f9"))
			style.border_color = Color.WHITE
			style.bg_color = Color("#0b1f2eee")
			key_lbl.add_theme_color_override("font_color", Color.WHITE)
			name_lbl.add_theme_color_override("font_color", Color("#e0f2fe"))
		elif charges > 0:
			_set_slot_shader(ui, false)
			cd_shade.visible = false
			ready_pip.visible = true
			ready_pip.color = base_col
			cd_lbl.text = ""
			style.border_color = base_col.lerp(Color.WHITE, flash_t * 0.65)
			style.bg_color = Color("#0d1426ee")
			key_lbl.add_theme_color_override("font_color", base_col)
			name_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			if max_charges > 1 and charges < max_charges and ratio > 0.01:
				recharge_bar.visible = true
				recharge_bar.offset_right = 76.0 * (1.0 - ratio)
			else:
				recharge_bar.visible = false
		else:
			_set_slot_shader(ui, true)
			cd_shade.visible = true
			cd_shade.offset_top = -82.0 * ratio
			recharge_bar.visible = false
			ready_pip.visible = false
			cd_lbl.add_theme_font_size_override("font_size", 20)
			cd_lbl.text = "%.1f" % rem
			cd_lbl.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
			style.border_color = Color("#283347")
			style.bg_color = Color("#060911ee")
			key_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
			name_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)


func _update_vignette(delta: float) -> void:
	_damage_vignette_flash = maxf(0.0, _damage_vignette_flash - delta * 2.4)
	var low_hp := 0.0
	if _hp_ratio > 0.0 and _hp_ratio < 0.30:
		low_hp = (0.30 - _hp_ratio) / 0.30 * (0.45 + 0.25 * sin(_pulse * 5.0))
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("intensity", clampf(maxf(_damage_vignette_flash, low_hp), 0.0, 1.0))


func _update_boss_bar() -> void:
	if _boss_ref == null:
		return
	var boss: EnemyBase = _boss_ref.get_ref() as EnemyBase
	if boss == null or not is_instance_valid(boss) or boss.is_dead():
		_boss_ref = null
		_boss_panel.hide()
		return
	_boss_bar.max_value = maxf(1.0, boss.max_health)
	_boss_bar.value = boss.current_health


func _on_slot_hovered(idx: int, slot_panel: PanelContainer) -> void:
	if idx < 0 or idx >= SKILL_TOOLTIPS.size():
		return
	var info: Dictionary = SKILL_TOOLTIPS[idx]
	_tooltip_title.text = info["title"]
	_tooltip_desc.text = info["desc"]
	_tooltip_panel.show()
	_tooltip_panel.position = Vector2(
		clampf(slot_panel.global_position.x - 90.0, 16.0, 960.0),
		slot_panel.global_position.y - 102.0
	)


func _on_slot_unhovered() -> void:
	_tooltip_panel.hide()


func _update_hp_bar_fx(delta: float) -> void:
	_hp_bar_flash = maxf(0.0, _hp_bar_flash - delta * 5.2)
	if _hp_trail_hold > 0.0:
		_hp_trail_hold = maxf(0.0, _hp_trail_hold - delta)
	elif _hp_trail_ratio > _hp_ratio:
		_hp_trail_ratio = maxf(_hp_ratio, _hp_trail_ratio - delta * 0.68)
	else:
		_hp_trail_ratio = _hp_ratio

	if _hp_fill_style != null:
		var base_fill := Color("#ef4444") if _hp_ratio < 0.30 else Color("#22c55e")
		_hp_fill_style.bg_color = base_fill.lerp(Color.WHITE, _hp_bar_flash)
	if _vitals_panel_style != null:
		_vitals_panel_style.border_color = UITheme.BORDER_SUBTLE.lerp(Color.WHITE, _hp_bar_flash)
	if _hp_trail_rect != null and _hp_bar != null:
		var chunk := _hp_trail_ratio - _hp_ratio
		if chunk > 0.002 and _hp_bar.size.x > 4.0:
			_hp_trail_rect.visible = true
			_hp_trail_rect.position = Vector2(_hp_ratio * _hp_bar.size.x, 1.0)
			_hp_trail_rect.size = Vector2(maxf(2.0, chunk * _hp_bar.size.x), maxf(2.0, _hp_bar.size.y - 2.0))
			_hp_trail_rect.color = Color("#ffffff").lerp(Color("#fb7185"), 1.0 - _hp_bar_flash * 0.7)
		else:
			_hp_trail_rect.visible = false
	if _hp_bar != null:
		_hp_bar.modulate = Color.WHITE.lerp(Color(1.65, 1.65, 1.65, 1.0), _hp_bar_flash)


func _on_player_damaged(new_hp: float, max_hp: float) -> void:
	_damage_vignette_flash = 0.85
	_hp_bar_flash = 1.0
	_hp_trail_ratio = maxf(_hp_trail_ratio, _hp_ratio)
	_hp_trail_hold = 0.14
	_on_hp_changed(new_hp, max_hp)


func _on_hp_changed(new_hp: float, max_hp: float) -> void:
	_hp_ratio = clampf(new_hp / maxf(1.0, max_hp), 0.0, 1.0)
	if _hp_ratio > _hp_trail_ratio:
		_hp_trail_ratio = _hp_ratio
	_hp_bar.max_value = maxf(1.0, max_hp)
	_hp_bar.value = new_hp
	_hp_label.text = "%d / %d" % [roundi(new_hp), roundi(max_hp)]


func _on_gold_changed(new_gold: int) -> void:
	if _gold_label != null:
		_gold_label.text = "%dg" % new_gold


func _on_ult_changed(charge: float, max_charge: float, active: bool) -> void:
	_ult_charge = charge
	_ult_max = maxf(1.0, max_charge)
	_ult_active = active


func _on_boss_spawned(boss: Node, boss_name: String) -> void:
	if boss == null:
		return
	_boss_ref = weakref(boss)
	_boss_name_lbl.text = boss_name.to_upper()
	_boss_panel.show()


func _on_area_started(_area_index: int, _theme: Dictionary) -> void:
	_boss_ref = null
	_boss_panel.hide()


func _build_empower_badge() -> void:
	_empower_badge = PanelContainer.new()
	_empower_badge.name = "EmpowerBadge"
	_empower_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_empower_badge.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.75, 0.52, 0.98, 0.85), 12.0, 6.0, 8, 2))
	_empower_badge.position = Vector2(822, 632)
	_empower_badge.visible = false
	$Root.add_child(_empower_badge)

	_empower_label = Label.new()
	_empower_label.add_theme_font_size_override("font_size", 12)
	_empower_label.add_theme_color_override("font_color", Color("#fef08a"))
	_empower_label.text = "EMPOWERED"
	_empower_badge.add_child(_empower_label)


func _on_dash_empower_changed(active: bool, remaining: float, _duration: float) -> void:
	if _empower_badge == null or _empower_label == null:
		return
	_empower_badge.visible = active
	if active:
		var sx := _skill_bar.position.x
		_empower_badge.position = Vector2(sx + _skill_bar.size.x + 14.0 if sx < 650.0 else sx - 196.0, 636.0)
		_empower_label.text = "NEXT HIT BUFF  •  %.1fs" % remaining


func _on_tutorial_step_changed(active: bool, step_idx: int, total_steps: int, _title: String, _instruction: String) -> void:
	if active:
		_area_label.text = "TUTORIAL  •  Step %d / %d" % [step_idx, total_steps]


func _on_wave_started(area_index: int, wave_index: int, total_waves: int) -> void:
	var theme := GameConfig.get_area_theme(area_index)
	if wave_index <= 0:
		_area_label.text = "AREA %d/%d  •  %s   |   Get Ready..." % [
			area_index, GameConfig.TOTAL_AREAS, str(theme.get("name", ""))
		]
	else:
		_area_label.text = "AREA %d/%d  •  %s   |   Wave %d/%d" % [
			area_index, GameConfig.TOTAL_AREAS, str(theme.get("name", "")), wave_index, total_waves
		]


func _apply_dev_ui_settings() -> void:
	if _ult_liquid_rect != null:
		_ult_liquid_rect.visible = GameEvents.ult_meter_style == GameConfig.UltMeterStyle.FLASHY_REACTOR_BAR
	match GameEvents.hud_layout_preset:
		GameConfig.HudLayoutPreset.CLASSIC_BOTTOM_CENTER:
			_vitals_panel.position = Vector2(473, 558)
			_vitals_panel.size = Vector2(334, 46)
			_skill_bar.position = Vector2(473, 614)
			_area_panel.position = Vector2(440, 12)
			_hint_label.position = Vector2(960, 16)
			if _ammo_panel != null:
				_ammo_panel.position = Vector2(24, 624)
		GameConfig.HudLayoutPreset.TACTICAL_BOTTOM_LEFT:
			_vitals_panel.position = Vector2(24, 558)
			_vitals_panel.size = Vector2(334, 46)
			_skill_bar.position = Vector2(24, 614)
			_area_panel.position = Vector2(440, 12)
			_hint_label.position = Vector2(960, 16)
			if _ammo_panel != null:
				_ammo_panel.position = Vector2(374, 624)
		GameConfig.HudLayoutPreset.MINIMAL_TOP_CORNER:
			_vitals_panel.position = Vector2(24, 8)
			_vitals_panel.size = Vector2(276, 42)
			_skill_bar.position = Vector2(928, 614)
			_area_panel.position = Vector2(440, 12)
			_hint_label.position = Vector2(24, 686)
			if _ammo_panel != null:
				_ammo_panel.position = Vector2(24, 608)


func _build_ammo_panel() -> void:
	_ammo_panel = PanelContainer.new()
	_ammo_panel.name = "AmmoPanel"
	_ammo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.22, 0.74, 0.97, 0.45), 14.0, 8.0, 9, 1))
	_ammo_panel.position = Vector2(24, 624)
	$Root.add_child(_ammo_panel)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	_ammo_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr)

	var title_lbl := Label.new()
	title_lbl.text = "RIFLE AMMO"
	title_lbl.add_theme_font_size_override("font_size", 10)
	title_lbl.add_theme_color_override("font_color", UITheme.TEXT_SECONDARY)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_lbl)

	_ammo_label = Label.new()
	_ammo_label.text = "6 / 6"
	_ammo_label.add_theme_font_size_override("font_size", 11)
	_ammo_label.add_theme_color_override("font_color", Color("#38bdf8"))
	hdr.add_child(_ammo_label)

	_ammo_strip = _BulletMagazineDisplay.new()
	_ammo_strip.custom_minimum_size = Vector2(128, 28)
	vbox.add_child(_ammo_strip)


func _on_ammo_changed(cur: int, max_val: int) -> void:
	_ammo_cur = cur
	_ammo_max = maxi(1, max_val)
	if _ammo_strip != null:
		_ammo_strip.set_ammo(_ammo_cur, _ammo_max)
	if _ammo_label != null:
		if _ammo_cur <= 0:
			_ammo_label.text = "0/%d  SLASH/DASH" % _ammo_max
			_ammo_label.add_theme_color_override("font_color", Color("#fb7185"))
		else:
			_ammo_label.text = "%d / %d" % [_ammo_cur, _ammo_max]
			_ammo_label.add_theme_color_override("font_color", Color("#38bdf8") if _ammo_cur > 2 else Color("#fbbf24"))


class _BulletMagazineDisplay extends Control:
	var _cur: int = 6
	var _max: int = 6
	var _pulse_flash: float = 0.0

	func set_ammo(cur: int, max_val: int) -> void:
		if cur > _cur:
			_pulse_flash = 1.0
		_cur = cur
		_max = maxi(1, max_val)
		queue_redraw()

	func _process(delta: float) -> void:
		if _pulse_flash > 0.0:
			_pulse_flash = maxf(0.0, _pulse_flash - delta * 4.0)
			queue_redraw()

	func _draw() -> void:
		var slot_w := 14.0
		var gap := 7.0
		var start_x := 4.0
		for i in range(_max):
			var x := start_x + float(i) * (slot_w + gap)
			var loaded := i < _cur
			var body_col := Color("#0f172a") if not loaded else Color("#e2e8f0").lerp(Color("#fde047"), _pulse_flash * 0.55)
			var tip_col := Color("#1e293b") if not loaded else Color("#00e5ff")
			var rim_col := Color("#334155") if not loaded else Color("#38bdf8")

			var casing := Rect2(Vector2(x, 10.0), Vector2(slot_w - 2.0, 16.0))
			draw_rect(casing, body_col, loaded)
			if not loaded:
				draw_rect(casing, rim_col, false, 1.2)
			var nose := PackedVector2Array([
				Vector2(x + (slot_w - 2.0) * 0.5, 1.5),
				Vector2(x + slot_w - 2.0, 10.0),
				Vector2(x, 10.0),
			])
			draw_colored_polygon(nose, tip_col)
			if loaded:
				draw_polyline(nose + PackedVector2Array([nose[0]]), Color.WHITE, 1.0)
