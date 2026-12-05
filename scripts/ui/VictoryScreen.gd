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

var _pop_tween: Tween = null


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
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	_pop_tween = ResultsViewBuilder.animate_pop_in(self, _panel, _stats_host)


func _on_again_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	play_again_requested.emit()


func _on_menu_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	main_menu_requested.emit()
