class_name Arena
extends Node2D

## Fixed single-screen dark shadow-neon arena:
## manages boundary collision walls, entity layers, and screen-shake camera.
## Visual background rendering lives cleanly in child ArenaEnvironment.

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
