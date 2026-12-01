class_name HealPickup
extends Area2D

## Dropped healing orb that restores player HP on touch.

var heal_amount: float = 25.0
var _pulse: float = 0.0


func _ready() -> void:
	collision_layer = 1 << 5 # Layer 6: pickups
	collision_mask = 1 << 1  # Layer 2: player
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	_pulse += delta
	# Gentle magnet toward nearby player
	var players := get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		var p := players[0] as Node2D
		if p != null and global_position.distance_to(p.global_position) < 95.0:
			global_position = global_position.move_toward(p.global_position, 220.0 * delta)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body != null and body.is_in_group("player") and body.has_method("heal"):
		body.heal(heal_amount)
		GameEvents.emit_vfx("hit", global_position, {"kind": "heal"})
		GameEvents.emit_sfx("heal")
		queue_free()


func _draw() -> void:
	var s := 1.0 + 0.14 * sin(_pulse * 5.0)
	draw_circle(Vector2.ZERO, 13.0 * s, Color(0.2, 0.83, 0.6, 0.25))
	draw_circle(Vector2.ZERO, 8.5 * s, Color("#34d399"))
	draw_line(Vector2(-4.5, 0), Vector2(4.5, 0), Color.WHITE, 2.2)
	draw_line(Vector2(0, -4.5), Vector2(0, 4.5), Color.WHITE, 2.2)
