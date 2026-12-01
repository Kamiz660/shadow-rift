class_name VictoryScreen
extends CanvasLayer

## End-of-level Victory Results screen displaying Threat Level Cyber-Skulls,
## highlighted Time Taken / Accuracy, Peak DPS / Damage Taken / Backstabs / Dash Resets,
## de-emphasized Enemies Defeated footer, and a greyed-out Next Level placeholder.

signal play_again_requested()
signal main_menu_requested()

@onready var _panel: PanelContainer = $Center/Panel
@onready var _stats_host: VBoxContainer = $Center/Panel/VBox/StatsHost
@onready var _next_btn: Button = $Center/Panel/VBox/Buttons/NextLevelButton
@onready var _again_btn: Button = $Center/Panel/VBox/Buttons/AgainButton
@onready var _menu_btn: Button = $Center/Panel/VBox/Buttons/MenuButton


func _ready() -> void:
	_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.9, 0.72, 0.3, 0.5), 26.0, 20.0, 12, 1))
	UITheme.style_button(_next_btn, "secondary")
	_next_btn.disabled = true
	UITheme.style_button(_again_btn, "primary")
	UITheme.style_button(_menu_btn, "ghost")


func show_victory(ult_charge: float, gold_earned: int = 0, summary: Dictionary = {}) -> void:
	var extra := "Ult: %d%%  •  Gold: %d" % [roundi(ult_charge), gold_earned]
	ResultsViewBuilder.populate_results(_stats_host, summary, true, extra)
	show()
	_panel.modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.94, 0.94)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.24)
	tw.parallel().tween_property(_panel, "scale", Vector2.ONE, 0.24)


func _on_again_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	play_again_requested.emit()


func _on_menu_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	main_menu_requested.emit()
