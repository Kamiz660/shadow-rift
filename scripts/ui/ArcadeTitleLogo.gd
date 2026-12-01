@tool
class_name ArcadeTitleLogo
extends Control

## Krillion-inspired heavy monospaced squared arcade title logo.
## Renders snapped geometric pixel-chamfered letterforms with crisp layered
## retro digital offset displacement (deep navy, electric cyan, and restrained
## hot-pink/crimson fringe) and a wide-tracked uppercase subtitle underneath.

@export var title_text: String = "SHADOW RIFT":
	set(value):
		title_text = value
		_rebuild_layout()

@export var subtitle_text: String = "CYBER-NINJA ACTION ROGUELITE":
	set(value):
		subtitle_text = value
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

@export var subtitle_unit_px: float = 2.0:
	set(value):
		subtitle_unit_px = maxf(1.0, value)
		_rebuild_layout()

@export var subtitle_spacing_px: float = 10.0:
	set(value):
		subtitle_spacing_px = value
		_rebuild_layout()

const TITLE_COLS := 12
const TITLE_ROWS := 13
const SUB_COLS := 5
const SUB_ROWS := 7

const COL_NAVY_SHADOW := Color(0.055, 0.125, 0.345, 0.98)
const COL_MAGENTA_DISP := Color(1.0, 0.14, 0.40, 0.72)
const COL_CYAN_DISP := Color(0.0, 0.87, 1.0, 0.95)
const COL_TITLE_FACE := Color(0.953, 0.976, 1.0, 1.0)
const COL_SUB_SHADOW := Color(0.05, 0.10, 0.28, 0.94)
const COL_SUB_FACE := Color(0.36, 0.87, 0.99, 0.92)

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

const SUB_GLYPHS := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
	"C": [".####", "#....", "#....", "#....", "#....", "#....", ".####"],
	"D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
	"G": [".####", "#....", "#....", "#..##", "#...#", "#...#", ".###."],
	"H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"I": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"],
	"J": ["..###", "....#", "....#", "....#", "#...#", "#...#", ".###."],
	"K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
	"L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"M": ["#...#", "##.##", "#.#.#", "#...#", "#...#", "#...#", "#...#"],
	"N": ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
	"Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
	"W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "##.##", "#...#"],
	"X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
	"Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
	"Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
	"-": [".....", ".....", ".....", "#####", ".....", ".....", "....."],
	"/": ["....#", "...#.", "...#.", "..#..", ".#...", ".#...", "#...."],
	":": [".....", "..#..", "..#..", ".....", "..#..", "..#..", "....."],
}

var _title_runs_cache: Dictionary = {}
var _sub_runs_cache: Dictionary = {}
var _title_rects: Array[Rect2] = []
var _subtitle_rects: Array[Rect2] = []
var _computed_size: Vector2 = Vector2(588.0, 90.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rebuild_layout()


func get_title_bounds() -> Vector2:
	return _computed_size


func _rebuild_layout() -> void:
	if _title_runs_cache.is_empty():
		_title_runs_cache = _compile_bitmap_table(TITLE_GLYPHS)
	if _sub_runs_cache.is_empty():
		_sub_runs_cache = _compile_bitmap_table(SUB_GLYPHS)

	var origin := Vector2(2.0, 2.0)
	_title_rects.clear()
	_subtitle_rects.clear()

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

	var title_bottom := origin.y + float(TITLE_ROWS) * unit_px
	var sub_origin := Vector2(origin.x + 2.0, title_bottom + 20.0)
	var sub_res := _layout_string(
		subtitle_text.to_upper(),
		sub_origin,
		_sub_runs_cache,
		SUB_COLS,
		subtitle_unit_px,
		subtitle_spacing_px,
		subtitle_spacing_px * 2.5,
		_subtitle_rects
	)

	var total_w := maxf(title_res.x, sub_res.x) + OFFSET_NAVY.x + 2.0
	var total_h := (sub_origin.y + float(SUB_ROWS) * subtitle_unit_px + 4.0) if not subtitle_text.is_empty() else (title_bottom + OFFSET_NAVY.y + 2.0)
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
	# 1. Deep dark-navy solid block shadow
	_draw_rect_pass(_title_rects, OFFSET_NAVY, COL_NAVY_SHADOW)
	# 2. Restrained hot-pink/red chromatic edge displacement
	_draw_rect_pass(_title_rects, OFFSET_MAGENTA, COL_MAGENTA_DISP)
	# 3. Crisp electric cyan retro digital displacement layer
	_draw_rect_pass(_title_rects, OFFSET_CYAN, COL_CYAN_DISP)
	# 4. Razor-sharp pale ice-white geometric face
	_draw_rect_pass(_title_rects, Vector2.ZERO, COL_TITLE_FACE)

	if not _subtitle_rects.is_empty():
		_draw_rect_pass(_subtitle_rects, Vector2(2.0, 2.0), COL_SUB_SHADOW)
		_draw_rect_pass(_subtitle_rects, Vector2.ZERO, COL_SUB_FACE)


func _draw_rect_pass(rects: Array[Rect2], offset: Vector2, col: Color) -> void:
	for r in rects:
		draw_rect(Rect2(r.position + offset, r.size), col, true)
