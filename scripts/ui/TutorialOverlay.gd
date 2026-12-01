class_name TutorialOverlay
extends CanvasLayer

## Compact, unobtrusive tutorial prompt banner with smooth fade transition and Skip button.

signal skip_requested()

@onready var _panel: PanelContainer = $Anchor/Panel
@onready var _step_label: Label = $Anchor/Panel/HBox/TextBox/StepLabel
@onready var _desc_label: Label = $Anchor/Panel/HBox/TextBox/DescLabel
@onready var _skip_btn: Button = $Anchor/Panel/HBox/SkipButton


func _ready() -> void:
	_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.BORDER_SUBTLE, 18.0, 10.0, 10, 1))
	UITheme.style_button(_skip_btn, "ghost")
	hide()
	if not GameEvents.tutorial_step_changed.is_connected(_on_step_changed):
		GameEvents.tutorial_step_changed.connect(_on_step_changed)


func _on_step_changed(active: bool, _step_idx: int, _total_steps: int, title: String, instruction: String) -> void:
	if not active:
		hide()
		return
	_step_label.text = title
	_desc_label.text = instruction
	if not visible:
		show()
	_panel.modulate.a = 0.0
	_panel.position.y = -8.0
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_panel, "modulate:a", 1.0, 0.22)
	tw.parallel().tween_property(_panel, "position:y", 0.0, 0.22)


func _on_skip_pressed() -> void:
	GameEvents.emit_sfx("ui_click")
	skip_requested.emit()
