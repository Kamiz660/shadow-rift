class_name Arena
extends Node2D

## Fixed single-screen dark shadow-neon arena with per-area color themes,
## boundary collision walls, entity layers, and screen-shake camera.

var _theme: Dictionary = GameConfig.AREA_THEMES[1]
var _shake_intensity: float = 0.0
var _shake_timer: float = 0.0
var _base_cam_pos: Vector2 = GameConfig.VIEWPORT_SIZE * 0.5
var _rng := RandomNumberGenerator.new()

@onready var camera: Camera2D = $Camera2D
@onready var pickups_layer: Node2D = $Pickups
@onready var enemies_layer: EnemyManager = $Enemies
@onready var projectiles_layer: Node2D = $Projectiles
@onready var vfx_layer: VFXManager = $VFX
@onready var player: Player = $Player
@onready var reticle: ReticleOverlay = $Reticle


func _ready() -> void:
	_rng.randomize()
	if camera != null:
		camera.position = _base_cam_pos
	_build_boundary_walls()
	if not GameEvents.screen_shake_requested.is_connected(_on_shake_requested):
		GameEvents.screen_shake_requested.connect(_on_shake_requested)
	if not GameEvents.area_started.is_connected(_on_area_started):
		GameEvents.area_started.connect(_on_area_started)
	if not GameEvents.damage_dealt.is_connected(_on_damage_dealt):
		GameEvents.damage_dealt.connect(_on_damage_dealt)


func _on_damage_dealt(target: Node, _amount: float, _bs: bool, _mp: bool, _pos: Vector2) -> void:
	if reticle != null and target != null and target.is_in_group("enemies"):
		reticle.trigger_pulse()


func _process(delta: float) -> void:
	if camera == null:
		return
	if _shake_timer > 0.0:
		_shake_timer -= delta
		camera.offset = Vector2(
			_rng.randf_range(-_shake_intensity, _shake_intensity),
			_rng.randf_range(-_shake_intensity, _shake_intensity)
		)
	else:
		camera.offset = Vector2.ZERO


func clear_arena_objects() -> void:
	for layer in [projectiles_layer, pickups_layer, vfx_layer]:
		if layer == null:
			continue
		for child in layer.get_children():
			child.queue_free()
	if enemies_layer != null:
		enemies_layer.clear_all()


func _on_area_started(_area_index: int, theme: Dictionary) -> void:
	_theme = theme
	queue_redraw()


func _on_shake_requested(intensity: float, duration: float) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_timer = maxf(_shake_timer, duration)
	if _shake_timer <= duration + 0.01:
		_shake_intensity = intensity


func _build_boundary_walls() -> void:
	var walls := StaticBody2D.new()
	walls.name = "ArenaWalls"
	walls.collision_layer = 1 # Layer 1: arena_bounds
	walls.collision_mask = 0
	add_child(walls)

	var r := GameConfig.ARENA_RECT
	var t := 40.0
	var rects := [
		Rect2(r.position.x - t, r.position.y - t, r.size.x + t * 2.0, t), # Top
		Rect2(r.position.x - t, r.position.y + r.size.y, r.size.x + t * 2.0, t), # Bottom
		Rect2(r.position.x - t, r.position.y, t, r.size.y), # Left
		Rect2(r.position.x + r.size.x, r.position.y, t, r.size.y), # Right
	]
	for box in rects:
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = box.size
		cs.shape = shape
		cs.position = box.position + box.size * 0.5
		walls.add_child(cs)


func _draw() -> void:
	# Outer dark void frame
	draw_rect(Rect2(Vector2.ZERO, GameConfig.VIEWPORT_SIZE), Color("#05060a"))

	var r := GameConfig.ARENA_RECT
	var floor_col: Color = _theme.get("floor", Color("#0b0d14"))
	var grid_col: Color = _theme.get("grid", Color("#192033"))
	var border_col: Color = _theme.get("border", Color("#38bdf8"))
	var accent_col: Color = _theme.get("accent", Color("#22d3ee"))

	draw_rect(r, floor_col)

	# Subtle tactical grid inside arena
	var step := 64.0
	var x := r.position.x + step
	while x < r.position.x + r.size.x:
		draw_line(Vector2(x, r.position.y), Vector2(x, r.position.y + r.size.y), grid_col, 1.0)
		x += step
	var y := r.position.y + step
	while y < r.position.y + r.size.y:
		draw_line(Vector2(r.position.x, y), Vector2(r.position.x + r.size.x, y), grid_col, 1.0)
		y += step

	# Center ritual sigil accent
	var center := r.position + r.size * 0.5
	draw_arc(center, 110.0, 0.0, TAU, 48, Color(accent_col, 0.14), 2.0)
	draw_arc(center, 165.0, 0.0, TAU, 56, Color(border_col, 0.08), 1.5)

	# Neon arena border
	draw_rect(r, Color(border_col, 0.25), false, 8.0)
	draw_rect(r, border_col, false, 2.2)
