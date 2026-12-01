@tool
class_name PixelGlitchFX
extends RefCounted

## Shared crisp two-layer digital glitch effect helper:
## 1. Directional displacement: sharp horizontal pixel-row slices shifted sideways
##    with restrained cyan/magenta chromatic offsets.
## 2. Scattered fragmentation: independent individual pixels & tiny rectangular
##    clusters breaking off anchor edges as short directional dashes.
## Zero Gaussian blur, zero smooth circular particles, >80% intact legibility.

const COL_CYAN := Color(0.0, 0.90, 1.0, 0.92)
const COL_MAGENTA := Color(1.0, 0.14, 0.42, 0.85)
const COL_ICE := Color(0.92, 0.98, 1.0, 0.92)

var auto_enabled: bool = false
var interval_min: float = 2.8
var interval_max: float = 4.4
var burst_duration: float = 0.22

var _next_timer: float = 3.2
var _burst_left: float = 0.0
var _reseed_timer: float = 0.0
var _slices: Array[Dictionary] = []
var _dashes: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _init(p_auto: bool = false, p_min_sec: float = 2.8, p_max_sec: float = 4.4) -> void:
	_rng.randomize()
	auto_enabled = p_auto
	interval_min = p_min_sec
	interval_max = p_max_sec
	_next_timer = _rng.randf_range(interval_min * 0.65, interval_max)


func is_glitching() -> bool:
	return _burst_left > 0.0


func has_active_visuals() -> bool:
	return _burst_left > 0.0 or not _dashes.is_empty()


func step(delta: float, anchor_rects: Array[Rect2], pixel_unit: float = 4.0) -> bool:
	var changed := false
	if auto_enabled and _burst_left <= 0.0:
		_next_timer -= delta
		if _next_timer <= 0.0:
			trigger_burst(anchor_rects, pixel_unit, burst_duration)
			_next_timer = _rng.randf_range(interval_min, interval_max)
			changed = true

	if _burst_left > 0.0:
		_burst_left = maxf(0.0, _burst_left - delta)
		_reseed_timer -= delta
		if _reseed_timer <= 0.0 and _burst_left > 0.03:
			_reseed_timer = 0.055
			_rebuild_slices(anchor_rects, pixel_unit)
		if _burst_left <= 0.0:
			_slices.clear()
		changed = true

	for i in range(_dashes.size() - 1, -1, -1):
		var d := _dashes[i]
		d["life"] = float(d["life"]) - delta
		if float(d["life"]) <= 0.0:
			_dashes.remove_at(i)
		else:
			d["pos"] = (d["pos"] as Vector2) + (d["vel"] as Vector2) * delta
		changed = true

	return changed


func trigger_burst(anchor_rects: Array[Rect2], pixel_unit: float = 4.0, duration: float = 0.22, dash_count: int = 11) -> void:
	_burst_left = maxf(_burst_left, duration)
	_reseed_timer = 0.055
	_rebuild_slices(anchor_rects, pixel_unit)
	_spawn_scattered_dashes(anchor_rects, pixel_unit, dash_count)


func compute_slice_dx(y_mid: float) -> float:
	if _burst_left <= 0.0 or _slices.is_empty():
		return 0.0
	for s in _slices:
		if y_mid >= float(s["y0"]) and y_mid <= float(s["y1"]):
			return float(s["dx"])
	return 0.0


func get_slices() -> Array[Dictionary]:
	return _slices


func draw_dashes(canvas: CanvasItem) -> void:
	for d in _dashes:
		var ratio := clampf(float(d["life"]) / maxf(0.01, float(d["max_life"])), 0.0, 1.0)
		var base_col: Color = d["col"]
		var col := Color(base_col.r, base_col.g, base_col.b, base_col.a * minf(1.0, ratio * 1.45))
		var p: Vector2 = d["pos"]
		var sz: Vector2 = d["size"]
		# Snap position cleanly for razor-sharp digital rectangles
		canvas.draw_rect(Rect2(Vector2(roundf(p.x), roundf(p.y)), sz), col, true)


func _rebuild_slices(anchor_rects: Array[Rect2], pixel_unit: float) -> void:
	_slices.clear()
	if anchor_rects.is_empty():
		return
	var min_y := 1e9
	var max_y := -1e9
	for r in anchor_rects:
		min_y = minf(min_y, r.position.y)
		max_y = maxf(max_y, r.end.y)
	var span_h := maxf(pixel_unit * 2.0, max_y - min_y)
	var slice_count := _rng.randi_range(2, 4)
	var u := maxf(2.0, pixel_unit)

	for _i in range(slice_count):
		var y0 := min_y + _rng.randf_range(0.0, maxf(1.0, span_h - u * 2.0))
		var band_h := u * float(_rng.randi_range(1, 2))
		var dir := -1.0 if _rng.randf() < 0.5 else 1.0
		var dx := dir * u * float(_rng.randi_range(1, 3))
		_slices.append({
			"y0": y0,
			"y1": y0 + band_h,
			"dx": dx,
			"chroma_dir": -dir,
		})


func _spawn_scattered_dashes(anchor_rects: Array[Rect2], pixel_unit: float, count: int) -> void:
	if anchor_rects.is_empty():
		return
	var u := maxf(2.0, pixel_unit)
	for _i in range(count):
		var src: Rect2 = anchor_rects[_rng.randi() % anchor_rects.size()]
		var px := _rng.randf_range(src.position.x, src.end.x)
		var py := _rng.randf_range(src.position.y, src.end.y)
		var horiz := _rng.randf() < 0.72
		var dir_x := (-1.0 if _rng.randf() < 0.5 else 1.0)
		var speed := _rng.randf_range(115.0, 265.0)
		var vel := Vector2(dir_x * speed, _rng.randf_range(-38.0, 38.0)) if horiz else Vector2(dir_x * _rng.randf_range(40.0, 120.0), (-1.0 if _rng.randf() < 0.5 else 1.0) * _rng.randf_range(95.0, 195.0))
		var dash_w := u * float(_rng.randi_range(1, 3)) if horiz else u
		var dash_h := u * 0.75 if horiz else u * float(_rng.randi_range(1, 2))
		var roll := _rng.randf()
		var col := COL_CYAN if roll < 0.52 else (COL_MAGENTA if roll < 0.82 else COL_ICE)
		var life := _rng.randf_range(0.11, 0.23)
		_dashes.append({
			"pos": Vector2(px, py),
			"vel": vel,
			"size": Vector2(dash_w, dash_h),
			"life": life,
			"max_life": life,
			"col": col,
		})
