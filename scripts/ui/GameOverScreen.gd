class_name GameOverScreen
extends CanvasLayer

signal retry_requested()
signal main_menu_requested()

@onready var _panel: PanelContainer = $Center/Panel
@onready var _summary: Label = $Center/Panel/VBox/SummaryLabel
@onready var _retry_btn: Button = $Center/Panel/VBox/Buttons/RetryButton
@onready var _menu_btn: Button = $Center/Panel/VBox/Buttons/MenuButton


func _ready() -> void:
	_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.97, 0.44, 0.44, 0.45), 28.0, 24.0, 12, 1))
	UITheme.style_button(_retry_btn, "primary")
	UITheme.style_button(_menu_btn, "ghost")


func show_result(area_reached: int, ult_charge: float, gold_earned: int = 0) -> void:
	_summary.text = "Fallen in Area %d / %d\nSaved Ult Charge Carried Over: %d%%   •   Gold Earned: %d" % [
		area_reached, GameConfig.TOTAL_AREAS, roundi(ult_charge), gold_earned
	]
	show()


func _on_retry_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	retry_requested.emit()


func _on_menu_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	main_menu_requested.emit()
