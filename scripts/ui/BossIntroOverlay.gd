class_name BossIntroOverlay
extends CanvasLayer

## Reusable SUPERHOT-inspired bold typographic boss encounter introduction.
## Briefly pauses gameplay (~1.85s), slams bold BOSS typography with distortion,
## shake, and synchronized sub-impact SFX, then cleanly restores gameplay.

const GLITCH_SHADER := preload("res://assets/shaders/boss_glitch.gdshader")

var _active: bool = false
var _elapsed: float = 0.0
var _shake_amp: float = 0.0
var _glitch_val: float = 0.0
var _mat: ShaderMaterial = null
var _base_box_pos: Vector2 = Vector2.ZERO

@onready var _backdrop: ColorRect = $Backdrop
@onready var _center: CenterContainer = $Center
@onready var _box: VBoxContainer = $Center/Box
@onready var _boss_word: Label = $Center/Box/BossWord
@onready var _boss_name: Label = $Center/Box/BossName
@onready var _slash_line: ColorRect = $Center/Box/SlashLine


func _ready() -> void:
	hide()
	_mat = ShaderMaterial.new()
	_mat.shader = GLITCH_SHADER
	_backdrop.material = _mat


func is_intro_active() -> bool:
	return _active


func play_boss_intro(boss_name: String, on_finished: Callable = Callable()) -> void:
	if _active:
		return
	_active = true
	_elapsed = 0.0
	_shake_amp = 14.0
	_glitch_val = 1.0

	_boss_name.text = _wide_track(boss_name.to_upper())
	_boss_word.modulate.a = 0.0
	_boss_name.modulate.a = 0.0
	_slash_line.modulate.a = 0.0
	_backdrop.modulate.a = 0.0
	_center.modulate.a = 1.0

	show()
	get_tree().paused = true

	await get_tree().process_frame
	_base_box_pos = _box.position
	_boss_word.pivot_offset = _boss_word.size * 0.5
	_boss_word.scale = Vector2(2.3, 2.3)

	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_backdrop, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(_boss_word, "modulate:a", 1.0, 0.06)
	tw.parallel().tween_property(_boss_word, "scale", Vector2.ONE, 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		GameEvents.emit_sfx("boss_slam", 0.02)
		GameEvents.emit_shake(10.0, 0.25)
	)
	tw.tween_property(_slash_line, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(_boss_name, "modulate:a", 1.0, 0.14)
	tw.tween_interval(1.15)
	tw.tween_property(_center, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_backdrop, "modulate:a", 0.0, 0.22)
	tw.tween_callback(func() -> void:
		_active = false
		_box.position = _base_box_pos
		hide()
		get_tree().paused = false
		if on_finished.is_valid():
			on_finished.call()
	)


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	_shake_amp = maxf(0.0, _shake_amp - delta * 36.0)
	_glitch_val = maxf(0.0, _glitch_val - delta * 2.2)
	if _mat != null:
		_mat.set_shader_parameter("time_sec", _elapsed)
		_mat.set_shader_parameter("glitch_strength", _glitch_val)
	if _shake_amp > 0.1 and _base_box_pos != Vector2.ZERO:
		_box.position = _base_box_pos + Vector2(
			randf_range(-_shake_amp, _shake_amp),
			randf_range(-_shake_amp * 0.6, _shake_amp * 0.6)
		)
	elif _base_box_pos != Vector2.ZERO:
		_box.position = _base_box_pos


static func _wide_track(text: String) -> String:
	var chars: Array[String] = []
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		if ch == " ":
			chars.append("  ")
		else:
			chars.append(ch)
	return " ".join(chars)
