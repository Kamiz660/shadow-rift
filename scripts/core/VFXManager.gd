class_name VFXManager
extends Node2D

## Listens to GameEvents.vfx_requested (and optional damage_dealt numbers when enabled
## in Dev Options) and spawns decoupled effect scenes.

const EFFECT_SCENES := {
	"teleport": preload("res://scenes/effects/TeleportEffect.tscn"),
	"rift_spin": preload("res://scenes/effects/RiftSpinEffect.tscn"),
	"melee_slash": preload("res://scenes/effects/MeleeSlashEffect.tscn"),
	"dash": preload("res://scenes/effects/DashEffect.tscn"),
	"hit": preload("res://scenes/effects/HitEffect.tscn"),
	"backstab_crit": preload("res://scenes/effects/BackstabCritEffect.tscn"),
}


func _ready() -> void:
	if not GameEvents.vfx_requested.is_connected(_on_vfx_requested):
		GameEvents.vfx_requested.connect(_on_vfx_requested)
	if not GameEvents.damage_dealt.is_connected(_on_damage_dealt):
		GameEvents.damage_dealt.connect(_on_damage_dealt)


func _on_vfx_requested(effect_name: String, world_pos: Vector2, params: Dictionary) -> void:
	if not EFFECT_SCENES.has(effect_name):
		return
	var packed: PackedScene = EFFECT_SCENES[effect_name]
	var fx := packed.instantiate() as Node2D
	if fx == null:
		return
	fx.global_position = world_pos
	add_child(fx)
	if fx.has_method("configure"):
		fx.configure(params)


func _on_damage_dealt(target: Node, amount: float, is_backstab: bool, is_mark_pop: bool, hit_pos: Vector2) -> void:
	if not GameEvents.show_damage_numbers:
		return
	if target != null and target.is_in_group("player"):
		return
	var lbl := Label.new()
	lbl.text = str(roundi(amount))
	lbl.position = hit_pos + Vector2(-12.0, -34.0)
	lbl.z_index = 40
	var col := Color("#e2e8f0")
	if is_backstab:
		col = Color("#fb7185")
	elif is_mark_pop:
		col = Color("#c084fc")
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_font_size_override("font_size", 18 if (is_backstab or is_mark_pop) else 14)
	add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 26.0, 0.45)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.45)
	tw.tween_callback(lbl.queue_free)
