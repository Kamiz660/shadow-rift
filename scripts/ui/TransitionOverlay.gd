class_name TransitionOverlay
extends CanvasLayer

## Smooth dimensional curtain & Area Title banner between areas and at run start.

@onready var _curtain: ColorRect = $Curtain
@onready var _banner: VBoxContainer = $Center/Banner
@onready var _area_title: Label = $Center/Banner/AreaTitle
@onready var _area_sub: Label = $Center/Banner/AreaSubtitle

var _tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	hide()


func is_transition_active() -> bool:
	return _tween != null and _tween.is_valid()


func cancel_transition() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_curtain.modulate.a = 0.0
	_banner.modulate.a = 0.0
	_banner.scale = Vector2.ONE
	hide()


func play_area_transition(area_index: int, theme: Dictionary, on_midpoint: Callable, on_finished: Callable = Callable()) -> void:
	cancel_transition()
	show()
	_area_title.text = "AREA %d / %d  •  %s" % [area_index, GameConfig.TOTAL_AREAS, str(theme.get("name", "")).to_upper()]
	_area_title.add_theme_color_override("font_color", theme.get("accent", Color("#22d3ee")))
	_area_sub.text = "Prepare yourself — Final Guardian awaits!" if area_index == GameConfig.TOTAL_AREAS else "Breathe. Clear the rift to advance."

	_curtain.modulate.a = 0.0
	_banner.modulate.a = 0.0
	_banner.scale = Vector2(0.95, 0.95)

	# Must remain bound to tree pause state so pressing ESC at round start pauses cleanly
	# instead of firing on_finished while RunManager.state is PAUSED.
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_BOUND)
	_tween = tw
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_curtain, "modulate:a", 0.92, 0.24)
	tw.parallel().tween_property(_banner, "modulate:a", 1.0, 0.26)
	tw.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.28)
	tw.tween_callback(func() -> void:
		if on_midpoint.is_valid():
			on_midpoint.call()
	)
	tw.tween_interval(0.75)
	tw.tween_property(_curtain, "modulate:a", 0.0, 0.36)
	tw.parallel().tween_property(_banner, "modulate:a", 0.0, 0.28)
	tw.tween_callback(func() -> void:
		_tween = null
		hide()
		if on_finished.is_valid():
			on_finished.call()
	)
