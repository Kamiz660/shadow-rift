class_name VictoryScreen
extends CanvasLayer

signal play_again_requested()
signal main_menu_requested()

@onready var _panel: PanelContainer = $Center/Panel
@onready var _summary: Label = $Center/Panel/VBox/SummaryLabel
@onready var _again_btn: Button = $Center/Panel/VBox/Buttons/AgainButton
@onready var _menu_btn: Button = $Center/Panel/VBox/Buttons/MenuButton


func _ready() -> void:
	_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.9, 0.72, 0.3, 0.5), 28.0, 24.0, 12, 1))
	UITheme.style_button(_again_btn, "primary")
	UITheme.style_button(_menu_btn, "ghost")


func show_victory(ult_charge: float, gold_earned: int = 0) -> void:
	_summary.text = "All %d Areas Cleared — Final Guardian Defeated!\nCarried Ult Charge: %d%%   •   Gold Earned: %d" % [
		GameConfig.TOTAL_AREAS, roundi(ult_charge), gold_earned
	]
	show()


func _on_again_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	play_again_requested.emit()


func _on_menu_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	main_menu_requested.emit()
