class_name UpgradeScreen
extends CanvasLayer

## Displays 3 UpgradeData choices with calm contrast, clear hierarchy, icons,
## [1/2/3] keyboard shortcuts, Gold Reroll, and subdued Decline-for-Gold footer.

signal upgrade_selected(upgrade: UpgradeData)
signal reroll_requested()
signal decline_for_gold_requested()

const CATEGORY_LABELS := {
	"stat": "STAT",
	"skill": "SKILL",
	"heal": "HEAL",
}

var _current_choices: Array[UpgradeData] = []
var _reroll_cost: int = 20
var _current_gold: int = 0

@onready var _gold_label: Label = $Center/VBox/GoldLabel
@onready var _cards_box: HBoxContainer = $Center/VBox/CardsBox
@onready var _reroll_btn: Button = $Center/VBox/FooterWrap/FooterRow/RerollButton
@onready var _decline_btn: Button = $Center/VBox/FooterWrap/FooterRow/DeclineButton


func show_choices(choices: Array[UpgradeData], decline_gold: int = 15, current_gold: int = 0, reroll_cost: int = 20) -> void:
	_current_choices = choices
	_current_gold = current_gold
	_reroll_cost = reroll_cost

	_gold_label.text = "Gold: %d" % current_gold
	_reroll_btn.text = "Reroll  (%dg)" % reroll_cost
	_reroll_btn.disabled = current_gold < reroll_cost
	UITheme.style_button(_reroll_btn, "secondary" if current_gold >= reroll_cost else "ghost")
	_reroll_btn.add_theme_font_size_override("font_size", 12)

	_decline_btn.text = "Decline all  (+%d Gold)" % decline_gold
	UITheme.style_button(_decline_btn, "ghost")
	_decline_btn.add_theme_font_size_override("font_size", 12)

	for child in _cards_box.get_children():
		child.queue_free()

	for idx in range(choices.size()):
		_cards_box.add_child(_build_card(choices[idx], idx + 1))

	show()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_1 and _current_choices.size() >= 1:
			_on_card_pressed(_current_choices[0])
			get_viewport().set_input_as_handled()
		elif k == KEY_2 and _current_choices.size() >= 2:
			_on_card_pressed(_current_choices[1])
			get_viewport().set_input_as_handled()
		elif k == KEY_3 and _current_choices.size() >= 3:
			_on_card_pressed(_current_choices[2])
			get_viewport().set_input_as_handled()


func _build_card(upg: UpgradeData, shortcut_num: int) -> Control:
	var rarity_col: Color = UITheme.RARITY_PALETTE.get(upg.rarity, UITheme.TEXT_SECONDARY)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(276, 306)
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color("#111623")
	base_style.border_color = Color(rarity_col, 0.42)
	base_style.set_border_width_all(1)
	base_style.border_width_top = 3
	base_style.set_corner_radius_all(10)
	base_style.set_content_margin_all(18)

	var hover_style := base_style.duplicate() as StyleBoxFlat
	hover_style.bg_color = Color("#161d2e")
	hover_style.border_color = Color(rarity_col, 0.85)
	panel.add_theme_stylebox_override("panel", base_style)

	panel.mouse_entered.connect(func() -> void: panel.add_theme_stylebox_override("panel", hover_style))
	panel.mouse_exited.connect(func() -> void: panel.add_theme_stylebox_override("panel", base_style))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(38, 38)
	var icon_style := StyleBoxFlat.new()
	icon_style.bg_color = Color(rarity_col, 0.1)
	icon_style.border_color = Color(rarity_col, 0.35)
	icon_style.set_border_width_all(1)
	icon_style.set_corner_radius_all(8)
	icon_box.add_theme_stylebox_override("panel", icon_style)
	var icon_ctrl := Control.new()
	icon_ctrl.custom_minimum_size = Vector2(34, 34)
	icon_ctrl.draw.connect(_draw_upgrade_icon.bind(icon_ctrl, upg.icon_id, rarity_col))
	icon_box.add_child(icon_ctrl)
	header.add_child(icon_box)

	var meta_col := VBoxContainer.new()
	meta_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_col.add_theme_constant_override("separation", 2)
	header.add_child(meta_col)

	var rarity_lbl := Label.new()
	rarity_lbl.text = "%s  •  %s" % [upg.rarity.to_upper(), str(CATEGORY_LABELS.get(upg.category, "STAT"))]
	rarity_lbl.add_theme_font_size_override("font_size", 11)
	rarity_lbl.add_theme_color_override("font_color", rarity_col)
	meta_col.add_child(rarity_lbl)

	var title := Label.new()
	title.text = upg.title
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", UITheme.TEXT_PRIMARY)
	meta_col.add_child(title)

	var sep := HSeparator.new()
	sep.modulate = Color("#263147")
	vbox.add_child(sep)

	var stats_rtl := RichTextLabel.new()
	stats_rtl.bbcode_enabled = true
	stats_rtl.fit_content = true
	stats_rtl.scroll_active = false
	stats_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_rtl.add_theme_font_size_override("normal_font_size", 14)

	var lines: Array[String] = []
	for b in upg.benefits:
		lines.append("[color=#86efac]+  %s[/color]" % b)
	for d in upg.drawbacks:
		lines.append("[color=#fca5a5]-  %s[/color]" % d)
	if lines.is_empty():
		lines.append("[color=#cbd5e1]%s[/color]" % upg.description)
	else:
		lines.append("")
		lines.append("[color=#94a3b8]%s[/color]" % upg.description)
	stats_rtl.text = "\n".join(lines)
	vbox.add_child(stats_rtl)

	var btn := Button.new()
	btn.text = "Choose  [%d]" % shortcut_num
	btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_button(btn, "secondary")
	btn.pressed.connect(_on_card_pressed.bind(upg))
	vbox.add_child(btn)

	return panel


func _draw_upgrade_icon(ctrl: Control, icon_id: String, rarity_col: Color) -> void:
	var c := ctrl.size * 0.5
	match icon_id:
		"sword":
			ctrl.draw_line(c + Vector2(-8, 8), c + Vector2(8, -8), UITheme.TEXT_PRIMARY, 2.5)
			ctrl.draw_line(c + Vector2(-6, 2), c + Vector2(-2, 6), rarity_col, 2.2)
		"dagger_crit":
			ctrl.draw_line(c + Vector2(-7, 7), c + Vector2(7, -7), Color("#fca5a5"), 2.5)
			ctrl.draw_circle(c + Vector2(7, -7), 2.8, rarity_col)
		"boots":
			var pts := PackedVector2Array([
				c + Vector2(-7, -7), c + Vector2(0, -7), c + Vector2(0, 2),
				c + Vector2(9, 4), c + Vector2(9, 9), c + Vector2(-7, 9)
			])
			ctrl.draw_colored_polygon(pts, rarity_col)
		"hourglass":
			ctrl.draw_polyline(PackedVector2Array([
				c + Vector2(-6, -8), c + Vector2(6, -8), c + Vector2(-6, 8),
				c + Vector2(6, 8), c + Vector2(-6, -8)
			]), rarity_col, 2.0)
		"heart":
			ctrl.draw_circle(c + Vector2(-3.5, -2), 4.5, Color("#86efac"))
			ctrl.draw_circle(c + Vector2(3.5, -2), 4.5, Color("#86efac"))
			ctrl.draw_colored_polygon(PackedVector2Array([
				c + Vector2(-8, 0), c + Vector2(8, 0), c + Vector2(0, 9)
			]), Color("#86efac"))
		"rift":
			ctrl.draw_arc(c, 8.0, 0.2, PI * 1.5, 16, Color("#7dd3fc"), 2.2)
			ctrl.draw_circle(c, 2.8, UITheme.TEXT_PRIMARY)
		"quiver":
			ctrl.draw_line(c + Vector2(-5, 8), c + Vector2(5, -8), rarity_col, 2.2)
			ctrl.draw_line(c + Vector2(0, 9), c + Vector2(9, -4), UITheme.TEXT_PRIMARY, 2.0)
		"dash_echo":
			ctrl.draw_colored_polygon(PackedVector2Array([
				c + Vector2(9, 0), c + Vector2(-4, -7), c + Vector2(-4, 7)
			]), rarity_col)
			ctrl.draw_line(c + Vector2(-10, 0), c + Vector2(-5, 0), UITheme.TEXT_PRIMARY, 2.0)
		"storm":
			ctrl.draw_arc(c, 8.5, 0.0, TAU, 18, Color("#fcd34d"), 2.0)
			ctrl.draw_line(c + Vector2(-6, -6), c + Vector2(6, 6), UITheme.TEXT_PRIMARY, 1.8)
			ctrl.draw_line(c + Vector2(-6, 6), c + Vector2(6, -6), UITheme.TEXT_PRIMARY, 1.8)
		"elixir":
			ctrl.draw_rect(Rect2(c + Vector2(-3, -9), Vector2(6, 3.5)), UITheme.TEXT_PRIMARY)
			ctrl.draw_circle(c + Vector2(0, 3), 7.0, Color("#86efac"))
		_:
			ctrl.draw_circle(c, 6.5, rarity_col)


func _on_card_pressed(upg: UpgradeData) -> void:
	GameEvents.emit_sfx("ui_click")
	hide()
	upgrade_selected.emit(upg)


func _on_reroll_pressed() -> void:
	if _current_gold < _reroll_cost:
		return
	GameEvents.emit_sfx("ui_click")
	reroll_requested.emit()


func _on_decline_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	hide()
	decline_for_gold_requested.emit()
