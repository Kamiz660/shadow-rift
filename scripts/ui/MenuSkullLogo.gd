@tool
class_name MenuSkullLogo
extends Control

## Oversized Cyber-Blue Threat Skull emblem anchored in the bottom-left empty
## Main Menu space, reusing ResultsViewBuilder's Cyber Skull design alongside a
## restrained two-layer directional-slice + scattered-dash cyber glitch burst.

@export var skull_scale: float = 2.65:
	set(value):
		skull_scale = maxf(1.0, value)
		queue_redraw()

var _palette: Dictionary = {}
var _glitch := PixelGlitchFX.new(true, 2.9, 4.6)
var _anchor_rects: Array[Rect2] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_palette = ResultsViewBuilder.get_threat_palette(5, true)
	custom_minimum_size = Vector2(96.0, 96.0)
	_rebuild_anchors()


func _rebuild_anchors() -> void:
	var c := custom_minimum_size * 0.5
	var hw := 12.0 * skull_scale
	var hh := 13.0 * skull_scale
	_anchor_rects = [Rect2(c - Vector2(hw, hh), Vector2(hw * 2.0, hh * 2.0))]


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not visible:
		return
	if _anchor_rects.is_empty():
		_rebuild_anchors()
	if _glitch.step(delta, _anchor_rects, 3.5):
		queue_redraw()


func trigger_glitch(duration: float = 0.22) -> void:
	if _anchor_rects.is_empty():
		_rebuild_anchors()
	_glitch.trigger_burst(_anchor_rects, 3.5, duration, 10)
	queue_redraw()


func _draw() -> void:
	if _palette.is_empty():
		_palette = ResultsViewBuilder.get_threat_palette(5, true)
	var center := size * 0.5
	var glitching := _glitch.is_glitching()
	var head_dx := 0.0
	if glitching:
		head_dx = _glitch.compute_slice_dx(center.y) * 0.45

	ResultsViewBuilder.draw_cyber_skull(
		self,
		center + Vector2(head_dx, 0.0),
		skull_scale,
		_palette,
		true,
		glitching,
		true
	)

	# Sharp blocky pixel-slice displacement overlays during glitch bursts
	if glitching:
		for s in _glitch.get_slices():
			var y0 := float(s["y0"])
			var bh := float(s["y1"]) - y0
			var dx := float(s["dx"])
			var col := PixelGlitchFX.COL_CYAN if dx >= 0.0 else PixelGlitchFX.COL_MAGENTA
			draw_rect(Rect2(Vector2(center.x - 13.0 * skull_scale + dx, y0), Vector2(26.0 * skull_scale, bh * 0.72)), Color(col.r, col.g, col.b, 0.34), true)

	_glitch.draw_dashes(self)
