class_name GameOverScreen
extends CanvasLayer

## Defeat Results screen showing Area reached, carried Ult %, and full tactical breakdown.

signal retry_requested()
signal main_menu_requested()

@onready var _panel: PanelContainer = $Center/Panel
@onready var _area_lbl: Label = $Center/Panel/VBox/AreaLabel
@onready var _stats_host: VBoxContainer = $Center/Panel/VBox/StatsHost
@onready var _retry_btn: Button = $Center/Panel/VBox/Buttons/RetryButton
@onready var _menu_btn: Button = $Center/Panel/VBox/Buttons/MenuButton

var _pop_tween: Tween = null


func _ready() -> void:
	_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.97, 0.44, 0.44, 0.45), 26.0, 20.0, 12, 1))
	UITheme.style_button(_retry_btn, "primary")
	UITheme.style_button(_menu_btn, "ghost")


func show_result(area_reached: int, ult_charge: float, gold_earned: int = 0, summary: Dictionary = {}) -> void:
	_area_lbl.text = "Fallen in Area %d / %d   •   Carried Ult Charge: %d%%" % [
		area_reached, GameConfig.TOTAL_AREAS, roundi(ult_charge)
	]
	ResultsViewBuilder.populate_results(_stats_host, summary, false, "Gold: %d" % gold_earned)
	show()
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	_pop_tween = ResultsViewBuilder.animate_pop_in(self, _panel, _stats_host)


func _on_retry_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	retry_requested.emit()


func _on_menu_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	main_menu_requested.emit()
