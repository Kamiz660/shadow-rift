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
	_panel.modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.95, 0.95)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.22)
	tw.parallel().tween_property(_panel, "scale", Vector2.ONE, 0.22)


func _on_retry_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	retry_requested.emit()


func _on_menu_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	main_menu_requested.emit()
