extends Node

## Global pooled SFX & dual-channel Music crossfade manager.
## Stays PROCESS_MODE_ALWAYS so UI clicks, boss slams, and music crossfades/ducking
## operate seamlessly while gameplay is paused or Boss Intro is active.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const POOL_SIZE := 16

var _streams: Dictionary = {}
var _music_streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _rng := RandomNumberGenerator.new()

var _music_a: AudioStreamPlayer = null
var _music_b: AudioStreamPlayer = null
var _active_slot: int = 0
var _current_track: String = ""
var _base_track: String = "combat_loop"
var _music_fade_tween: Tween = null
var _music_state_gain: float = 0.55
var _prev_ult_active: bool = false

var master_volume: float = 0.85
var sfx_volume: float = 0.85
var bgm_volume: float = 0.72
var muted: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		add_child(player)
		_players.append(player)

	_music_a = AudioStreamPlayer.new()
	_music_a.name = "MusicPlayerA"
	_music_b = AudioStreamPlayer.new()
	_music_b.name = "MusicPlayerB"
	add_child(_music_a)
	add_child(_music_b)

	_load_sfx_library()
	_load_music_library()
	if not Engine.is_editor_hint() and _music_streams.has("combat_loop"):
		play_music("combat_loop", 0.8)

	if not GameEvents.sfx_requested.is_connected(_on_sfx_requested):
		GameEvents.sfx_requested.connect(_on_sfx_requested)
	if not GameEvents.run_state_changed.is_connected(_on_run_state_changed):
		GameEvents.run_state_changed.connect(_on_run_state_changed)
	if not GameEvents.area_started.is_connected(_on_area_started):
		GameEvents.area_started.connect(_on_area_started)
	if not GameEvents.boss_spawned.is_connected(_on_boss_spawned):
		GameEvents.boss_spawned.connect(_on_boss_spawned)
	if not GameEvents.ult_charge_changed.is_connected(_on_ult_charge_changed):
		GameEvents.ult_charge_changed.connect(_on_ult_charge_changed)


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


func _load_music_library() -> void:
	for track_name in ["combat_loop", "boss_malakor", "blade_storm_ult"]:
		var path := "%s%s.wav" % [MUSIC_DIR, track_name]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStreamWAV:
				var wav := stream as AudioStreamWAV
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
				wav.loop_begin = 0
				wav.loop_end = maxi(1, roundi(wav.get_length() * float(wav.mix_rate)))
				_music_streams[track_name] = wav
			elif stream is AudioStream:
				_music_streams[track_name] = stream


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


func play_music(track_name: String, fade_sec: float = 0.45) -> void:
	if not _music_streams.has(track_name):
		return
	if _current_track == track_name and _get_active_music_player().playing:
		_refresh_music_volumes()
		return

	_current_track = track_name
	var outgoing := _get_active_music_player()
	_active_slot = 1 - _active_slot
	var incoming := _get_active_music_player()

	incoming.stream = _music_streams[track_name]
	incoming.volume_db = -60.0
	incoming.play()

	if _music_fade_tween != null and _music_fade_tween.is_valid():
		_music_fade_tween.kill()
	var target_db := _compute_music_db()
	if fade_sec <= 0.02:
		incoming.volume_db = target_db
		outgoing.stop()
		return

	_music_fade_tween = create_tween()
	_music_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_fade_tween.tween_property(incoming, "volume_db", target_db, fade_sec)
	if outgoing.playing:
		_music_fade_tween.parallel().tween_property(outgoing, "volume_db", -60.0, fade_sec)
		_music_fade_tween.tween_callback(outgoing.stop)


func set_audio_settings(p_master: float, p_sfx: float, p_muted: bool, p_bgm: float = bgm_volume) -> void:
	master_volume = clampf(p_master, 0.0, 1.0)
	sfx_volume = clampf(p_sfx, 0.0, 1.0)
	bgm_volume = clampf(p_bgm, 0.0, 1.0)
	muted = p_muted
	_refresh_music_volumes()


func export_audio_settings() -> Dictionary:
	return {
		"master_volume": master_volume,
		"sfx_volume": sfx_volume,
		"bgm_volume": bgm_volume,
		"muted": muted,
	}


func _compute_music_db() -> float:
	if muted or master_volume <= 0.001 or bgm_volume <= 0.001:
		return -80.0
	var linear := clampf(master_volume * bgm_volume * _music_state_gain * 0.65, 0.0001, 1.0)
	return linear_to_db(linear)


func _refresh_music_volumes() -> void:
	var active := _get_active_music_player()
	if active != null and active.playing:
		active.volume_db = _compute_music_db()


func _get_active_music_player() -> AudioStreamPlayer:
	return _music_a if _active_slot == 0 else _music_b


func _on_run_state_changed(state_name: String) -> void:
	match state_name:
		"PLAYING", "TUTORIAL":
			_music_state_gain = 1.0
			if _current_track == "":
				play_music(_base_track, 0.5)
			else:
				_refresh_music_volumes()
		"UPGRADING", "PAUSED", "MENU":
			_music_state_gain = 0.45
			_refresh_music_volumes()
		"VICTORY", "GAME_OVER":
			_music_state_gain = 0.50
			_base_track = "combat_loop"
			play_music("combat_loop", 0.8)


func _on_area_started(_area_index: int, _theme: Dictionary) -> void:
	_base_track = "combat_loop"
	if not _prev_ult_active:
		play_music("combat_loop", 0.55)


func _on_boss_spawned(_boss: Node, _boss_name: String) -> void:
	_base_track = "boss_malakor"
	if not _prev_ult_active:
		play_music("boss_malakor", 0.35)


func _on_ult_charge_changed(_charge: float, _max_charge: float, active: bool) -> void:
	if active == _prev_ult_active:
		return
	_prev_ult_active = active
	if active:
		play_music("blade_storm_ult", 0.14)
	else:
		play_music(_base_track, 0.55)


func _on_sfx_requested(sfx_name: String, pitch_variance: float) -> void:
	play_sfx(sfx_name, pitch_variance)
