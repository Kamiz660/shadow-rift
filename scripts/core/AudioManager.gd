extends Node

## Global pooled SFX manager.
## Stays PROCESS_MODE_ALWAYS so UI clicks and boss slams work cleanly during
## PauseMenu and BossIntroOverlay freezes.

const SFX_DIR := "res://assets/audio/sfx/"
const POOL_SIZE := 16

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _rng := RandomNumberGenerator.new()

var master_volume: float = 0.85
var sfx_volume: float = 0.85
var muted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		add_child(player)
		_players.append(player)

	_load_sfx_library()

	if not GameEvents.sfx_requested.is_connected(_on_sfx_requested):
		GameEvents.sfx_requested.connect(_on_sfx_requested)


func _load_sfx_library() -> void:
	var names := [
		"attack_throw", "stab_hit", "backstab_crit", "rift_throw", "rift_blink",
		"rift_spin", "hunter_throw", "dash", "dash_reset", "dash_empower",
		"mark_apply", "mark_pop", "blade_storm_start", "blade_storm_tick",
		"rebirth", "enemy_telegraph", "enemy_telegraph_melee",
		"enemy_telegraph_ranged", "enemy_telegraph_heavy", "malakor_summon",
		"enemy_attack", "player_hurt", "heal", "ui_click", "area_clear",
		"boss_slam", "skill_ready",
	]
	for sfx_name in names:
		var path := "%s%s.wav" % [SFX_DIR, sfx_name]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStream:
				_streams[sfx_name] = stream


func play_sfx(sfx_name: String, pitch_variance: float = 0.06) -> void:
	if muted or master_volume <= 0.001 or sfx_volume <= 0.001:
		return
	var stream: AudioStream = _streams.get(sfx_name, null)
	if stream == null and sfx_name.begins_with("enemy_telegraph"):
		stream = _streams.get("enemy_telegraph", null)
	if stream == null or _players.is_empty():
		return
	var player := _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	player.stream = stream
	var linear := clampf(master_volume * sfx_volume, 0.0001, 1.0)
	player.volume_db = linear_to_db(linear)
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_variance, pitch_variance)
	player.play()


func set_audio_settings(p_master: float, p_sfx: float, p_muted: bool) -> void:
	master_volume = clampf(p_master, 0.0, 1.0)
	sfx_volume = clampf(p_sfx, 0.0, 1.0)
	muted = p_muted


func export_audio_settings() -> Dictionary:
	return {
		"master_volume": master_volume,
		"sfx_volume": sfx_volume,
		"muted": muted,
	}


func _on_sfx_requested(sfx_name: String, pitch_variance: float) -> void:
	play_sfx(sfx_name, pitch_variance)
