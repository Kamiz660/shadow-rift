extends Node

## Global pooled SFX & adaptive crossfading music manager.
## Stays PROCESS_MODE_ALWAYS so UI clicks, boss slams, and music crossfades/ducking
## work cleanly during PauseMenu, UpgradeScreen, and BossIntroOverlay freezes.

const SFX_DIR := "res://assets/audio/sfx/"
const MUSIC_SFX_DIR := "res://assets/audio/music_sfx/"
const MUSIC_DIR := "res://assets/audio/music/"
const POOL_SIZE := 16
const SYNTH_POOL_SIZE := 6

const MUSIC_TRACKS := {
	"menu": "menu_theme.ogg",
	"combat": "combat_theme.ogg",
	"void_combat": "void_combat_theme.ogg",
	"boss": "boss_theme.ogg",
	"ronin_shamisen": "ronin_shamisen_theme.ogg",
	"breakcore_overdrive": "breakcore_overdrive_theme.ogg",
	"reactive_score": "reactive_score_theme.ogg",
}

const INSTRUMENT_OCTAVES := {
	"pluck_koto": [48, 60, 72],
	"warm_keys": [48, 60, 72],
	"cello_bass": [36, 48],
}

const VARIANT_CLASSIC := 0
const VARIANT_KINETIC := 1
const VARIANT_RAIL := 2
const VARIANT_SEKIRO := 3
const VARIANT_MUSICAL := 4

const SFX_VARIANT_SUFFIXES := ["", "_cyber", "_rail", "_steel"]
const ATTACK_SFX_GROUPS := {
	"attack_throw": "rifle",
	"stab_hit": "melee",
	"backstab_crit": "melee",
	"rift_throw": "rift",
	"rift_blink": "rift",
	"rift_spin": "rift",
	"hunter_throw": "rifle",
	"harpoon_pierce": "melee",
	"dash": "dash",
	"dash_reset": "dash",
	"dash_empower": "dash",
	"mark_pop": "dash",
	"blade_storm_start": "melee",
	"blade_storm_tick": "melee",
	"enemy_attack": "melee",
	"player_hurt": "melee",
	"boss_slam": "melee",
}
const STEEL_MULTI_VARIATIONS := ["attack_throw_steel", "stab_hit_steel", "rift_throw_steel", "dash_steel", "harpoon_pierce_steel"]

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_idx: int = 0
var _last_var_idx: Dictionary = {}
var _rng := RandomNumberGenerator.new()

var _instrument_streams: Dictionary = {}
var _synth_players: Array[AudioStreamPlayer] = []
var _synth_next_idx: int = 0
var _music_engine := MusicalCombatEngine.new()
var _scheduled_notes: Array[Dictionary] = []
var _synth_paused: bool = false

var _music_streams: Dictionary = {}
var _music_players: Array[AudioStreamPlayer] = []
var _active_music_slot: int = 0
var _slot_gains: Array[float] = [0.0, 0.0]
var _current_track_id: String = ""
var _music_duck_factor: float = 1.0
var _music_tween: Tween = null
var _duck_tween: Tween = null
var _current_area: int = 1
var _boss_active: bool = false
var _in_menu: bool = true

var master_volume: float = 0.85
var sfx_volume: float = 0.85
var music_volume: float = 0.70
var muted: bool = false
var sfx_rifle_variant: int = 3
var sfx_melee_variant: int = 3
var sfx_rift_variant: int = 3
var sfx_dash_variant: int = 3
var music_track_override: String = "auto"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for i in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		add_child(player)
		_players.append(player)

	for i in range(SYNTH_POOL_SIZE):
		var sp := AudioStreamPlayer.new()
		sp.name = "SynthVoice_%d" % i
		add_child(sp)
		_synth_players.append(sp)

	for i in range(2):
		var music_player := AudioStreamPlayer.new()
		music_player.name = "MusicPlayer_%d" % i
		music_player.volume_db = -80.0
		add_child(music_player)
		_music_players.append(music_player)

	var saved := SaveSystem.load_settings()
	if not saved.is_empty():
		apply_audio_settings(saved)

	_load_sfx_library()
	_load_instrument_samples()
	_load_music_library()

	if not GameEvents.sfx_requested.is_connected(_on_sfx_requested):
		GameEvents.sfx_requested.connect(_on_sfx_requested)
	if not GameEvents.run_state_changed.is_connected(_on_run_state_changed):
		GameEvents.run_state_changed.connect(_on_run_state_changed)
	if not GameEvents.area_started.is_connected(_on_area_started):
		GameEvents.area_started.connect(_on_area_started)
	if not GameEvents.boss_spawned.is_connected(_on_boss_spawned):
		GameEvents.boss_spawned.connect(_on_boss_spawned)


func _process(delta: float) -> void:
	if _synth_paused:
		return
	_music_engine.tick(delta)
	if _scheduled_notes.is_empty():
		return
	var remaining: Array[Dictionary] = []
	for item in _scheduled_notes:
		var t := float(item.get("delay", 0.0)) - delta
		if t <= 0.0:
			_play_musical_note(item)
		else:
			item["delay"] = t
			remaining.append(item)
	_scheduled_notes = remaining


func _load_instrument_samples() -> void:
	var note_labels := {36: "C2", 48: "C3", 60: "C4", 72: "C5"}
	for inst in INSTRUMENT_OCTAVES.keys():
		var octs: Array = INSTRUMENT_OCTAVES[inst]
		for base_midi in octs:
			var label: String = note_labels.get(base_midi, "C4")
			var key := "%s_%d" % [inst, base_midi]
			var path := "%s%s_%s.wav" % [MUSIC_SFX_DIR, inst, label]
			if ResourceLoader.exists(path):
				var stream := load(path)
				if stream is AudioStream:
					_instrument_streams[key] = stream


func _load_sfx_library() -> void:
	var names := [
		"attack_throw", "stab_hit", "backstab_crit", "rift_throw", "rift_blink",
		"rift_spin", "hunter_throw", "harpoon_pierce", "dash", "dash_reset",
		"dash_empower", "mark_apply", "mark_pop", "blade_storm_start",
		"blade_storm_tick", "parry_light", "parry_heavy", "parry_perfect",
		"rebirth", "enemy_telegraph", "enemy_telegraph_melee",
		"enemy_telegraph_ranged", "enemy_telegraph_heavy", "malakor_summon",
		"enemy_attack", "player_hurt", "heal", "ui_click", "area_clear",
		"boss_slam", "skill_ready",
	]
	for sfx_name in names:
		for suffix in SFX_VARIANT_SUFFIXES:
			var key := "%s%s" % [sfx_name, suffix]
			var path := "%s%s.wav" % [SFX_DIR, key]
			if ResourceLoader.exists(path):
				var stream := load(path)
				if stream is AudioStream:
					_streams[key] = stream
			for v_idx in range(3):
				var v_key := "%s%s_%d" % [sfx_name, suffix, v_idx]
				var v_path := "%s%s.wav" % [SFX_DIR, v_key]
				if ResourceLoader.exists(v_path):
					var v_stream := load(v_path)
					if v_stream is AudioStream:
						_streams[v_key] = v_stream


func _load_music_library() -> void:
	for track_id in MUSIC_TRACKS.keys():
		var path := "%s%s" % [MUSIC_DIR, MUSIC_TRACKS[track_id]]
		if ResourceLoader.exists(path):
			var stream := load(path)
			if stream is AudioStreamOggVorbis:
				(stream as AudioStreamOggVorbis).loop = true
			if stream is AudioStream:
				_music_streams[track_id] = stream


func _pick_variation_key(base_key: String) -> String:
	if not (base_key in STEEL_MULTI_VARIATIONS):
		return base_key
	var last_i := int(_last_var_idx.get(base_key, -1))
	var cand_indices := []
	for i in range(3):
		var vk := "%s_%d" % [base_key, i]
		if _streams.has(vk) and i != last_i:
			cand_indices.append(i)
	if not cand_indices.is_empty():
		var chosen: int = int(cand_indices[_rng.randi_range(0, cand_indices.size() - 1)])
		_last_var_idx[base_key] = chosen
		return "%s_%d" % [base_key, chosen]
	return base_key


func _get_group_variant(group: String) -> int:
	match group:
		"rifle":
			return clampi(sfx_rifle_variant, 0, VARIANT_MUSICAL)
		"melee":
			return clampi(sfx_melee_variant, 0, VARIANT_MUSICAL)
		"rift":
			return clampi(sfx_rift_variant, 0, VARIANT_MUSICAL)
		"dash":
			return clampi(sfx_dash_variant, 0, VARIANT_MUSICAL)
		_:
			return VARIANT_CLASSIC


func _resolve_sfx_key(sfx_name: String) -> String:
	if sfx_name in ["parry_light", "parry_heavy", "parry_perfect"]:
		var parry_key := "%s_steel" % sfx_name
		if _streams.has(parry_key):
			return parry_key
	var group: String = ATTACK_SFX_GROUPS.get(sfx_name, "")
	var variant := _get_group_variant(group)
	if variant > 0 and variant < SFX_VARIANT_SUFFIXES.size():
		var alt_key := "%s%s" % [sfx_name, SFX_VARIANT_SUFFIXES[variant]]
		if alt_key in STEEL_MULTI_VARIATIONS:
			var picked := _pick_variation_key(alt_key)
			if _streams.has(picked):
				return picked
		if _streams.has(alt_key):
			return alt_key
	return sfx_name


func _try_play_musical_replacement(base_name: String, extra_idx: int) -> bool:
	## Plays Musical (Acoustic) notes INSTEAD of overlapping WAV SFX when a slot is set to VARIANT_MUSICAL.
	if base_name in ["parry_light", "parry_heavy"]:
		return sfx_melee_variant == VARIANT_MUSICAL
	if base_name == "parry_perfect":
		return sfx_dash_variant == VARIANT_MUSICAL

	var group: String = ATTACK_SFX_GROUPS.get(base_name, "")
	if _get_group_variant(group) != VARIANT_MUSICAL:
		return false

	match base_name:
		"attack_throw", "hunter_throw":
			_trigger_musical_cue("rifle_shot", {})
		"stab_hit":
			_trigger_musical_cue("melee_slash", {"hit_count": 1})
		"backstab_crit":
			_trigger_musical_cue("backstab", {})
		"rift_throw":
			_trigger_musical_cue("rift_throw", {})
		"rift_blink":
			# Handled as single resolved chord by rift_spin right after blink
			return true
		"rift_spin":
			_trigger_musical_cue("rift_collect", {"from_teleport": true, "hit_count": 1})
		"harpoon_pierce":
			_trigger_musical_cue("harpoon_pierce", {"index": extra_idx})
		"dash", "dash_empower":
			_trigger_musical_cue("dash_launch", {})
		"dash_reset":
			_trigger_musical_cue("dash_mark_pop", {"chain": extra_idx})
		"mark_pop":
			# Handled as single chord by dash_reset so Mark Pop doesn't double-fire
			return true
		"blade_storm_start", "blade_storm_tick":
			_trigger_musical_cue("storm_pulse", {})
		"enemy_attack", "player_hurt", "boss_slam":
			return false
		_:
			return false
	return true


func play_sfx(sfx_name: String, pitch_variance: float = 0.06) -> void:
	if muted or master_volume <= 0.001 or sfx_volume <= 0.001:
		return
	var base_name := sfx_name
	var pitch_shift := 1.0
	var gain_db_trim := 0.0
	var extra_idx := 1

	# Support indexed layer cues cleanly without audio clipping:
	#   "harpoon_pierce_2" -> deeper punch -> rising cut shimmer
	#   "dash_reset_3"     -> escalated chain intensity
	if sfx_name.begins_with("harpoon_pierce_"):
		extra_idx = maxi(1, int(sfx_name.trim_prefix("harpoon_pierce_")))
		base_name = "harpoon_pierce"
		pitch_shift = 1.0 + minf(0.18, float(extra_idx - 1) * 0.055)
		gain_db_trim = -minf(3.0, float(extra_idx - 1) * 0.9)
	elif sfx_name.begins_with("dash_reset_"):
		extra_idx = maxi(1, int(sfx_name.trim_prefix("dash_reset_")))
		base_name = "dash_reset"
		pitch_shift = 1.0 + minf(0.24, float(extra_idx - 1) * 0.065)

	if _try_play_musical_replacement(base_name, extra_idx):
		return

	var resolved_key := _resolve_sfx_key(base_name)
	var stream: AudioStream = _streams.get(resolved_key, _streams.get(base_name, null))
	if stream == null and base_name.begins_with("enemy_telegraph"):
		stream = _streams.get("enemy_telegraph", null)
	if stream == null or _players.is_empty():
		return
	var player := _players[_next_idx]
	_next_idx = (_next_idx + 1) % _players.size()
	player.stream = stream
	var linear := clampf(master_volume * sfx_volume, 0.0001, 1.0)
	player.volume_db = linear_to_db(linear) + gain_db_trim
	player.pitch_scale = pitch_shift + _rng.randf_range(-pitch_variance, pitch_variance)
	player.play()


func play_music(track_id: String, fade_sec: float = 0.65) -> void:
	if _music_streams.is_empty():
		_load_music_library()
	if _music_players.size() < 2:
		return
	var stream: AudioStream = _music_streams.get(track_id, null)
	if stream == null:
		return

	if track_id == _current_track_id and _music_players[_active_music_slot].playing:
		_apply_music_volumes()
		return

	_current_track_id = track_id
	_music_engine.set_active_track(track_id)
	var incoming := 1 - _active_music_slot
	var outgoing := _active_music_slot
	_active_music_slot = incoming

	var in_player := _music_players[incoming]
	var out_player := _music_players[outgoing]
	in_player.stream = stream
	in_player.play(0.0)

	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()

	if not is_inside_tree() or fade_sec <= 0.02:
		_slot_gains[incoming] = 1.0
		_slot_gains[outgoing] = 0.0
		if out_player.playing:
			out_player.stop()
		_apply_music_volumes()
		return

	var start_in := _slot_gains[incoming]
	var start_out := _slot_gains[outgoing]
	_music_tween = create_tween()
	_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_music_tween.tween_method(
		func(p: float) -> void:
			_slot_gains[incoming] = lerpf(start_in, 1.0, p)
			_slot_gains[outgoing] = lerpf(start_out, 0.0, p)
			_apply_music_volumes(),
		0.0, 1.0, fade_sec
	)
	_music_tween.tween_callback(func() -> void:
		if out_player.playing and _active_music_slot != outgoing:
			out_player.stop()
	)


func get_current_track_id() -> String:
	return _current_track_id


func _set_music_duck(target_duck: float, fade_sec: float = 0.25) -> void:
	var clamped := clampf(target_duck, 0.0, 1.0)
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	if not is_inside_tree() or fade_sec <= 0.02:
		_music_duck_factor = clamped
		_apply_music_volumes()
		return
	var start_duck := _music_duck_factor
	_duck_tween = create_tween()
	_duck_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_duck_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_duck_tween.tween_method(
		func(p: float) -> void:
			_music_duck_factor = lerpf(start_duck, clamped, p)
			_apply_music_volumes(),
		0.0, 1.0, fade_sec
	)


func _apply_music_volumes() -> void:
	for i in range(_music_players.size()):
		var player := _music_players[i]
		if player == null:
			continue
		if muted or master_volume <= 0.001 or music_volume <= 0.001 or _slot_gains[i] <= 0.0005:
			player.volume_db = -80.0
		else:
			var linear := clampf(master_volume * music_volume * _music_duck_factor * _slot_gains[i], 0.0001, 1.0)
			player.volume_db = linear_to_db(linear)


func set_audio_settings(p_master: float, p_sfx: float, p_muted: bool, p_music: float = -1.0) -> void:
	master_volume = clampf(p_master, 0.0, 1.0)
	sfx_volume = clampf(p_sfx, 0.0, 1.0)
	if p_music >= 0.0:
		music_volume = clampf(p_music, 0.0, 1.0)
	muted = p_muted
	_apply_music_volumes()


func set_attack_sfx_variants(rifle_v: int, melee_v: int, rift_v: int, dash_v: int) -> void:
	sfx_rifle_variant = clampi(rifle_v, 0, VARIANT_MUSICAL)
	sfx_melee_variant = clampi(melee_v, 0, VARIANT_MUSICAL)
	sfx_rift_variant = clampi(rift_v, 0, VARIANT_MUSICAL)
	sfx_dash_variant = clampi(dash_v, 0, VARIANT_MUSICAL)


func set_all_attack_sfx_variant(v: int) -> void:
	var c := clampi(v, 0, VARIANT_MUSICAL)
	set_attack_sfx_variants(c, c, c, c)


func get_unified_attack_sfx_variant() -> int:
	if sfx_rifle_variant == sfx_melee_variant and sfx_melee_variant == sfx_rift_variant and sfx_rift_variant == sfx_dash_variant:
		return sfx_rifle_variant
	return -1


func set_music_track_override(track_override: String, preview_now: bool = true) -> void:
	music_track_override = track_override if (track_override == "auto" or MUSIC_TRACKS.has(track_override)) else "auto"
	if preview_now and is_inside_tree():
		if music_track_override != "auto":
			play_music(music_track_override, 0.45)
		elif _in_menu:
			play_music("menu", 0.45)
		else:
			play_music(_resolve_combat_track(), 0.45)


func apply_audio_settings(settings: Dictionary) -> void:
	set_audio_settings(
		float(settings.get("master_volume", master_volume)),
		float(settings.get("sfx_volume", sfx_volume)),
		bool(settings.get("muted", muted)),
		float(settings.get("music_volume", music_volume))
	)
	set_attack_sfx_variants(
		int(settings.get("sfx_rifle_variant", sfx_rifle_variant)),
		int(settings.get("sfx_melee_variant", sfx_melee_variant)),
		int(settings.get("sfx_rift_variant", sfx_rift_variant)),
		int(settings.get("sfx_dash_variant", sfx_dash_variant))
	)
	var ovr := str(settings.get("music_track_override", music_track_override))
	music_track_override = ovr if (ovr == "auto" or MUSIC_TRACKS.has(ovr)) else "auto"


func export_audio_settings() -> Dictionary:
	return {
		"master_volume": master_volume,
		"sfx_volume": sfx_volume,
		"music_volume": music_volume,
		"muted": muted,
		"sfx_rifle_variant": sfx_rifle_variant,
		"sfx_melee_variant": sfx_melee_variant,
		"sfx_rift_variant": sfx_rift_variant,
		"sfx_dash_variant": sfx_dash_variant,
		"music_track_override": music_track_override,
	}


func _resolve_combat_track() -> String:
	if music_track_override != "auto" and MUSIC_TRACKS.has(music_track_override):
		return music_track_override
	if _boss_active:
		return "boss"
	if _current_area >= 4:
		return "void_combat"
	return "combat"


func _on_run_state_changed(state_name: String) -> void:
	match state_name:
		"MENU":
			_in_menu = true
			_synth_paused = false
			_boss_active = false
			_current_area = 1
			_music_engine.reset_phrase()
			var menu_track := music_track_override if (music_track_override != "auto" and MUSIC_TRACKS.has(music_track_override)) else "menu"
			play_music(menu_track, 0.75)
			_set_music_duck(1.0, 0.30)
		"TUTORIAL":
			_in_menu = false
			_synth_paused = false
			_boss_active = false
			_current_area = 1
			play_music("menu", 0.60)
			_set_music_duck(0.72, 0.30)
		"PLAYING":
			_in_menu = false
			_synth_paused = false
			_set_music_duck(1.0, 0.30)
			play_music(_resolve_combat_track(), 0.65)
		"PAUSED", "UPGRADING":
			_synth_paused = true
			_scheduled_notes.clear()
			_set_music_duck(0.42, 0.25)
		"GAME_OVER", "VICTORY":
			_in_menu = false
			_synth_paused = false
			_boss_active = false
			_scheduled_notes.clear()
			play_music("menu", 0.90)
			_set_music_duck(0.65, 0.40)


func _on_area_started(area_index: int, _theme: Dictionary) -> void:
	_in_menu = false
	_current_area = area_index
	_boss_active = false
	if _current_track_id == "combat" or _current_track_id == "void_combat" or _current_track_id == "boss":
		play_music(_resolve_combat_track(), 0.70)


func _on_boss_spawned(_boss: Node, _boss_name: String) -> void:
	_in_menu = false
	_boss_active = true
	_set_music_duck(1.0, 0.20)
	play_music(_resolve_combat_track(), 0.42)


func _on_sfx_requested(sfx_name: String, pitch_variance: float) -> void:
	play_sfx(sfx_name, pitch_variance)


func _trigger_musical_cue(cue_name: String, meta: Dictionary) -> void:
	if _synth_paused or muted or master_volume <= 0.001 or sfx_volume <= 0.001:
		return
	var notes := _music_engine.process_cue(cue_name, meta)
	for n in notes:
		var delay := float(n.get("delay", 0.0))
		if delay <= 0.002:
			_play_musical_note(n)
		elif _scheduled_notes.size() < 12:
			_scheduled_notes.append(n)


func _play_musical_note(note: Dictionary) -> void:
	if _synth_players.is_empty() or _instrument_streams.is_empty():
		return
	var inst := str(note.get("instrument", "pluck_koto"))
	var midi := int(note.get("midi", 60))
	var octs: Array = INSTRUMENT_OCTAVES.get(inst, [60])
	var best_base := int(octs[0])
	var best_diff := 999
	for b in octs:
		var d := absi(midi - int(b))
		if d < best_diff:
			best_diff = d
			best_base = int(b)
	var key := "%s_%d" % [inst, best_base]
	var stream: AudioStream = _instrument_streams.get(key, null)
	if stream == null:
		return

	# Oldest-voice stealing across the 6-voice dedicated musical pool
	var sp := _synth_players[_synth_next_idx]
	_synth_next_idx = (_synth_next_idx + 1) % _synth_players.size()
	sp.stop()
	sp.stream = stream
	sp.pitch_scale = pow(2.0, float(midi - best_base) / 12.0)

	var base_lin := clampf(master_volume * sfx_volume, 0.0001, 1.0)
	sp.volume_db = linear_to_db(base_lin) + float(note.get("gain_db", -4.0))
	sp.play()
