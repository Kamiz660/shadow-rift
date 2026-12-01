@tool
class_name CyberGlitchButton
extends Button

## Menu button augmented with a sharp, restrained two-layer cyber-glitch burst
## on hover/focus (directional pixel-slice bars + scattered pixel dashes),
## keeping the label clean and crisp at all times.

var _glitch := PixelGlitchFX.new(false)
var _anchors: Array[Rect2] = []


func _ready() -> void:
	mouse_entered.connect(_on_hover_trigger)
	focus_entered.connect(_on_hover_trigger)
	resized.connect(_update_anchors)
	_update_anchors()


func _update_anchors() -> void:
	_anchors = [Rect2(Vector2(4.0, 4.0), Vector2(maxf(20.0, size.x - 8.0), maxf(16.0, size.y - 8.0)))]


func _on_hover_trigger() -> void:
	if disabled:
		return
	if _anchors.is_empty():
		_update_anchors()
	_glitch.trigger_burst(_anchors, 3.0, 0.22, 10)
	queue_redraw()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not visible:
		return
	if _glitch.has_active_visuals():
		if _anchors.is_empty():
			_update_anchors()
		if _glitch.step(delta, _anchors, 3.0):
			queue_redraw()


func _draw() -> void:
	if disabled or not _glitch.has_active_visuals():
		return
	if _glitch.is_glitching():
		for s in _glitch.get_slices():
			var y0 := clampf(float(s["y0"]), 2.0, maxf(4.0, size.y - 6.0))
			var bh := float(s["y1"]) - y0
			var dx := float(s["dx"])
			var bar_col := PixelGlitchFX.COL_CYAN if dx >= 0.0 else PixelGlitchFX.COL_MAGENTA
			draw_rect(Rect2(Vector2(maxf(0.0, dx), y0), Vector2(size.x * 0.72, clampf(bh * 0.75, 2.0, 6.0))), Color(bar_col.r, bar_col.g, bar_col.b, 0.26), true)
	_glitch.draw_dashes(self)
