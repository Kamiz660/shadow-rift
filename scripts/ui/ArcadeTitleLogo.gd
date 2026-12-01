@tool
class_name ArcadeTitleLogo
extends Control

## Krillion-inspired heavy monospaced squared arcade title logo.
## Renders italic-slanted (~9 deg) geometric pixel-chamfered letterforms with
## crisp layered retro digital offset displacement (midnight navy, electric cyan,
## restrained hot-pink/crimson fringe), a thin clean divider bar underneath, and
## a timed two-layer glitch effect (directional pixel slices + scattered dashes).

@export var title_text: String = "SHADOW RIFT":
	set(value):
		title_text = value
		_rebuild_layout()

@export var unit_px: float = 4.0:
	set(value):
		unit_px = maxf(1.0, value)
		_rebuild_layout()

@export var letter_spacing_px: float = 10.0:
	set(value):
		letter_spacing_px = value
		_rebuild_layout()

@export var word_spacing_px: float = 28.0:
	set(value):
		word_spacing_px = value
		_rebuild_layout()

@export var italic_tan: float = 0.16:
	set(value):
		italic_tan = value
		_rebuild_layout()

const TITLE_COLS := 12
const TITLE_ROWS := 13

const COL_NAVY_SHADOW := Color(0.055, 0.125, 0.345, 0.98)
const COL_MAGENTA_DISP := Color(1.0, 0.14, 0.40, 0.74)
const COL_CYAN_DISP := Color(0.0, 0.87, 1.0, 0.95)
const COL_TITLE_FACE := Color(0.953, 0.976, 1.0, 1.0)

const OFFSET_NAVY := Vector2(6.5, 6.5)
const OFFSET_MAGENTA := Vector2(-2.0, 1.5)
const OFFSET_CYAN := Vector2(3.0, 3.0)

const TITLE_GLYPHS := {
	"S": [
		".##########.",
		"############",
		"############",
		"###.........",
		"###.........",
		".#########..",
		"############",
		"..#########.",
		".........###",
		".........###",
		"############",
		"############",
		".##########.",
	],
	"H": [
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"############",
		"############",
		"############",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
	],
	"A": [
		".##########.",
		"############",
		"############",
		"###......###",
		"###......###",
		"###......###",
		"############",
		"############",
		"############",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
	],
	"D": [
		"###########.",
		"############",
		"############",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"############",
		"############",
		"###########.",
	],
	"O": [
		".##########.",
		"############",
		"############",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"############",
		"############",
		".##########.",
	],
	"W": [
		"###......###",
		"###......###",
		"###......###",
		"###......###",
		"###..##..###",
		"###..##..###",
		"###..##..###",
		"###..##..###",
		"###..##..###",
		"############",
		"############",
		".####..####.",
		".###....###.",
	],
	"R": [
		"###########.",
		"############",
		"############",
		"###......###",
		"###......###",
		"###########.",
		"#########...",
		"###..######.",
		"###.....####",
		"###......###",
		"###......###",
		"###......###",
		"###......###",
	],
	"I": [
		".##########.",
		"############",
		"############",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
		"############",
		"############",
		".##########.",
	],
	"F": [
		"############",
		"############",
		"############",
		"###.........",
		"###.........",
		"#########...",
		"#########...",
		"#########...",
		"###.........",
		"###.........",
		"###.........",
		"###.........",
		"###.........",
	],
	"T": [
		"############",
		"############",
		"############",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
		"....####....",
	],
	"-": [
		"............",
		"............",
		"............",
		"............",
		"............",
		"..########..",
		"..########..",
		"..########..",
		"............",
		"............",
		"............",
		"............",
		"............",
	],
}

var _title_runs_cache: Dictionary = {}
var _title_rects: Array[Rect2] = []
var _computed_size: Vector2 = Vector2(604.0, 74.0)
var _divider_w: float = 592.0
var _glitch := PixelGlitchFX.new(true, 2.8, 4.3)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rebuild_layout()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not visible:
		return
	if _glitch.step(delta, _title_rects, unit_px):
		queue_redraw()


func trigger_glitch(duration: float = 0.22) -> void:
	_glitch.trigger_burst(_title_rects, unit_px, duration, 12)
	queue_redraw()


func get_title_bounds() -> Vector2:
	return _computed_size


func _rebuild_layout() -> void:
	if _title_runs_cache.is_empty():
		_title_runs_cache = _compile_bitmap_table(TITLE_GLYPHS)

	var origin := Vector2(2.0, 2.0)
	_title_rects.clear()

	var title_res := _layout_string(
		title_text.to_upper(),
		origin,
		_title_runs_cache,
		TITLE_COLS,
		unit_px,
		letter_spacing_px,
		word_spacing_px,
		_title_rects
	)

	var title_h := float(TITLE_ROWS) * unit_px
	var italic_extra := title_h * maxf(0.0, italic_tan)
	_divider_w = title_res.x + italic_extra * 0.45
	var total_w := title_res.x + italic_extra + OFFSET_NAVY.x + 4.0
	var divider_y := origin.y + title_h + 16.0
	var total_h := divider_y + 8.0
	_computed_size = Vector2(total_w, total_h)
	custom_minimum_size = _computed_size
	queue_redraw()


func _compile_bitmap_table(table: Dictionary) -> Dictionary:
	var compiled: Dictionary = {}
	for key in table.keys():
		var rows: Array = table[key]
		var runs: Array[Rect2] = []
		for r in range(rows.size()):
			var line: String = str(rows[r])
			var c := 0
			while c < line.length():
				if line[c] == "#":
					var start_c := c
					while c < line.length() and line[c] == "#":
						c += 1
					runs.append(Rect2(float(start_c), float(r), float(c - start_c), 1.0))
				else:
					c += 1
		compiled[key] = runs
	return compiled


func _layout_string(
	text: String,
	origin: Vector2,
	cache: Dictionary,
	glyph_cols: int,
	px_unit: float,
	spacing: float,
	word_space: float,
	out_rects: Array[Rect2]
) -> Vector2:
	var cursor_x := origin.x
	var max_x := origin.x
	var glyph_w := float(glyph_cols) * px_unit

	for i in range(text.length()):
		var ch := text[i]
		if ch == " ":
			cursor_x += word_space
			continue
		var runs: Array = cache.get(ch, cache.get("-", []))
		for r_val in runs:
			var r: Rect2 = r_val
			out_rects.append(Rect2(
				cursor_x + r.position.x * px_unit,
				origin.y + r.position.y * px_unit,
				r.size.x * px_unit,
				r.size.y * px_unit
			))
		max_x = cursor_x + glyph_w
		if i + 1 < text.length() and text[i + 1] != " ":
			cursor_x += glyph_w + spacing
		else:
			cursor_x += glyph_w
	return Vector2(max_x, origin.y)


func _draw() -> void:
	# Layer passes back-to-front with ~9 deg forward italic skew & crisp slice offsets
	_draw_slanted_pass(_title_rects, OFFSET_NAVY, COL_NAVY_SHADOW, true)
	_draw_slanted_pass(_title_rects, OFFSET_MAGENTA, COL_MAGENTA_DISP, true)
	_draw_slanted_pass(_title_rects, OFFSET_CYAN, COL_CYAN_DISP, true)
	_draw_slanted_pass(_title_rects, Vector2.ZERO, COL_TITLE_FACE, true)

	# Thin decorative Cyber-Ninja divider bar under SHADOW RIFT
	var div_y := 2.0 + float(TITLE_ROWS) * unit_px + 15.0
	draw_rect(Rect2(Vector2(4.0, div_y + 2.0), Vector2(_divider_w, 2.0)), Color(0.05, 0.11, 0.30, 0.9), true)
	draw_rect(Rect2(Vector2(2.0, div_y), Vector2(18.0, 2.0)), Color(1.0, 0.14, 0.42, 0.92), true)
	draw_rect(Rect2(Vector2(24.0, div_y), Vector2(maxf(40.0, _divider_w - 24.0), 2.0)), Color(0.0, 0.87, 1.0, 0.82), true)

	# Scattered directional pixel dashes breaking outward during glitch bursts
	_glitch.draw_dashes(self)


func _draw_slanted_pass(rects: Array[Rect2], offset: Vector2, col: Color, apply_glitch: bool) -> void:
	var ref_bottom := 2.0 + float(TITLE_ROWS) * unit_px
	for r in rects:
		var slice_dx := 0.0
		if apply_glitch:
			slice_dx = _glitch.compute_slice_dx(r.position.y + r.size.y * 0.5)
		var y0 := r.position.y + offset.y
		var y1 := r.end.y + offset.y
		var skew0 := (ref_bottom - r.position.y) * italic_tan
		var skew1 := (ref_bottom - r.end.y) * italic_tan
		var x0_top := r.position.x + skew0 + offset.x + slice_dx
		var x1_top := r.end.x + skew0 + offset.x + slice_dx
		var x0_bot := r.position.x + skew1 + offset.x + slice_dx
		var x1_bot := r.end.x + skew1 + offset.x + slice_dx
		draw_colored_polygon(PackedVector2Array([
			Vector2(x0_top, y0),
			Vector2(x1_top, y0),
			Vector2(x1_bot, y1),
			Vector2(x0_bot, y1),
		]), col)
