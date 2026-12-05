@tool
class_name MusicalCombatEngine
extends RefCounted

## Music-theory harmonic state machine & cue scheduler for Shadow Rift.
## Translates combat actions into key-locked, chord-progressive musical phrases
## using warm acoustic/cinematic instruments (Koto pluck, Velvet Keys, Cello Pizz)
## without ever delaying physical combat SFX or clashing with active music keys.

const TRACK_PROFILES := {
	"reactive_score": {
		"root": 57, # A3
		"bpm": 124.0,
		"scale": [0, 3, 5, 7, 10], # A Minor Pentatonic
		"chords": [
			[0, 3, 7, 10],    # Am7
			[-4, 0, 3, 7],    # Fmaj7
			[3, 7, 10, 14],   # Cmaj7/add9
			[-2, 2, 5, 10],   # G6/sus4
		],
	},
	"combat": {
		"root": 54, # F#3
		"bpm": 132.0,
		"scale": [0, 1, 5, 7, 8, 10], # F# Phrygian
		"chords": [
			[0, 5, 7, 10],    # F#m7sus
			[1, 5, 8, 12],    # Gmaj7(#11)
			[-2, 1, 5, 8],    # Em
			[0, 5, 7, 12],    # F#m
		],
	},
	"void_combat": {
		"root": 52, # E3
		"bpm": 138.0,
		"scale": [0, 1, 5, 7, 8, 10], # E Phrygian
		"chords": [
			[0, 5, 7, 10],    # Em
			[1, 5, 8, 12],    # F
			[-2, 1, 5, 8],    # Dm
			[0, 5, 7, 12],    # Em
		],
	},
	"boss": {
		"root": 48, # C3
		"bpm": 150.0,
		"scale": [0, 1, 4, 5, 7, 8, 10], # C Phrygian Dominant
		"chords": [
			[0, 4, 7, 10],    # C7
			[1, 5, 8, 12],    # Db
			[-2, 1, 5, 8],    # Bbm
			[0, 4, 7, 12],    # C
		],
	},
	"ronin_shamisen": {
		"root": 57, # A3
		"bpm": 126.0,
		"scale": [0, 2, 3, 7, 8], # A Hirajoshi
		"chords": [
			[0, 3, 7, 12],    # Am
			[-4, 0, 7, 8],    # Fmaj7(#11)
			[2, 7, 8, 14],    # Bsus/Am9
			[0, 3, 7, 8],     # Am(b6)
		],
	},
	"breakcore_overdrive": {
		"root": 50, # D3
		"bpm": 160.0,
		"scale": [0, 3, 5, 7, 10], # D Minor Pentatonic
		"chords": [
			[0, 3, 7, 10],    # Dm7
			[-4, 0, 3, 7],    # Bbmaj7
			[3, 7, 10, 14],   # Fmaj9
			[5, 8, 10, 14],   # C/Gm
		],
	},
	"menu": {
		"root": 50, # D3
		"bpm": 90.0,
		"scale": [0, 3, 5, 7, 10],
		"chords": [
			[0, 3, 7, 10],
			[-4, 0, 3, 7],
			[3, 7, 10, 14],
			[-2, 2, 5, 10],
		],
	},
}

var _active_track: String = "reactive_score"
var _beat_pos: float = 0.0
var _bar_idx: int = 0
var _motif_step: int = 0
var _storm_step: int = 0
var _idle_sec: float = 0.0
var _combo_count: int = 0
var _combo_decay_sec: float = 0.0
var _backstab_cd: float = 0.0
var _kill_cd: float = 0.0


func set_active_track(track_id: String) -> void:
	if TRACK_PROFILES.has(track_id):
		_active_track = track_id
	else:
		_active_track = "reactive_score"


func get_active_profile() -> Dictionary:
	return TRACK_PROFILES.get(_active_track, TRACK_PROFILES["reactive_score"])


func get_current_chord() -> Array:
	var prof := get_active_profile()
	var chords: Array = prof["chords"]
	return chords[_bar_idx % chords.size()]


func reset_phrase() -> void:
	_motif_step = 0
	_storm_step = 0
	_combo_count = 0
	_beat_pos = 0.0
	_bar_idx = 0


func tick(delta: float) -> void:
	var prof := get_active_profile()
	var bpm := float(prof.get("bpm", 124.0))
	_beat_pos += delta * (bpm / 60.0)
	while _beat_pos >= 4.0:
		_beat_pos -= 4.0
		_bar_idx = (_bar_idx + 1) % 64

	_idle_sec += delta
	if _idle_sec >= 1.6:
		_motif_step = 0

	if _combo_decay_sec > 0.0:
		_combo_decay_sec -= delta
		if _combo_decay_sec <= 0.0:
			_combo_count = 0

	_backstab_cd = maxf(0.0, _backstab_cd - delta)
	_kill_cd = maxf(0.0, _kill_cd - delta)


func process_cue(cue_name: String, meta: Dictionary = {}) -> Array[Dictionary]:
	## Converts a Shadow Rift gameplay cue into harmonized acoustic instrument notes.
	var notes: Array[Dictionary] = []
	var prof := get_active_profile()
	var root := int(prof["root"])
	var scale: Array = prof["scale"]
	var chord: Array = get_current_chord()
	var combo_boost := 12 if _combo_count >= 10 else 0

	match cue_name:
		"rifle_shot":
			_idle_sec = 0.0
			_bump_combo(1)
			# 4-step patterned pluck (Root -> Fifth -> Third -> Octave/Passing) with accent dynamics
			var pattern := [int(chord[0]), int(chord[2]), int(chord[1]), int(scale[(_motif_step + 1) % scale.size()]) + 12]
			var step_idx := _motif_step % pattern.size()
			var rel := int(pattern[step_idx])
			var octave_up := 12 if step_idx < 3 else 0
			var accent_db := -5.5 if step_idx == 0 else (-8.5 if step_idx == 2 else -11.0)
			notes.append({
				"instrument": "pluck_koto",
				"midi": root + rel + octave_up + (12 if _combo_count >= 16 and step_idx == 3 else 0),
				"gain_db": accent_db,
				"pan": -0.18 if (step_idx % 2 == 0) else 0.18,
				"delay": 0.0,
			})
			_motif_step = (_motif_step + 1) % 8

		"melee_slash":
			_idle_sec = 0.0
			var hit_count := int(meta.get("hit_count", 0))
			_bump_combo(2 if hit_count > 0 else 1)
			notes.append({
				"instrument": "cello_bass",
				"midi": root + int(chord[0]) - 12,
				"gain_db": -5.0 if hit_count > 0 else -9.0,
				"pan": 0.0,
				"delay": 0.0,
			})
			if hit_count > 0:
				notes.append({
					"instrument": "pluck_koto",
					"midi": root + int(chord[2]) + 12 + combo_boost,
					"gain_db": -6.5,
					"pan": 0.15,
					"delay": 0.0,
				})

		"rift_throw":
			_idle_sec = 0.0
			_bump_combo(1)
			# Setup anticipation interval (3rd + 5th tension pluck)
			notes.append({
				"instrument": "pluck_koto",
				"midi": root + int(chord[1]) + 12,
				"gain_db": -7.0,
				"pan": -0.22,
				"delay": 0.0,
			})

		"rift_collect":
			_idle_sec = 0.0
			var from_tp := bool(meta.get("from_teleport", false))
			var hit_count := int(meta.get("hit_count", 0))
			_bump_combo(2 if from_tp else 1)
			notes.append({
				"instrument": "warm_keys",
				"midi": root + int(chord[0]) + 12,
				"gain_db": -5.5 if from_tp else -7.5,
				"pan": 0.0,
				"delay": 0.0,
			})
			if from_tp or hit_count > 0:
				notes.append({
					"instrument": "warm_keys",
					"midi": root + int(chord[2]) + 12,
					"gain_db": -7.5,
					"pan": 0.25,
					"delay": 0.03,
				})

		"harpoon_pierce":
			_idle_sec = 0.0
			_bump_combo(2)
			var p_idx := maxi(0, int(meta.get("index", 1)) - 1)
			var degree := int(chord[p_idx % chord.size()])
			var oct := 12 + (12 if p_idx >= 3 else 0)
			notes.append({
				"instrument": "warm_keys",
				"midi": root + degree + oct,
				"gain_db": -5.0 - minf(3.0, float(p_idx) * 0.8),
				"pan": clampf(-0.35 + float(p_idx) * 0.25, -0.5, 0.5),
				"delay": 0.0,
			})

		"mark_apply":
			# Soft harmonic crystal chime signaling active Mark tension
			notes.append({
				"instrument": "warm_keys",
				"midi": root + int(chord[3]) + 12,
				"gain_db": -10.5,
				"pan": 0.2,
				"delay": 0.0,
			})

		"dash_launch":
			_idle_sec = 0.0
			notes.append({
				"instrument": "pluck_koto",
				"midi": root + int(chord[2]) + 12,
				"gain_db": -9.5,
				"pan": 0.0,
				"delay": 0.0,
			})

		"dash_mark_pop":
			_idle_sec = 0.0
			_bump_combo(4)
			var chain := maxi(1, int(meta.get("chain", 1)))
			# Chain ladder transposes cleanly up the active scale per consecutive reset!
			var lift := int(scale[mini(chain - 1, scale.size() - 1)]) + (12 if chain >= 4 else 0)
			notes.append({
				"instrument": "cello_bass",
				"midi": root + int(chord[0]) - 12,
				"gain_db": -3.5,
				"pan": 0.0,
				"delay": 0.0,
			})
			notes.append({
				"instrument": "warm_keys",
				"midi": root + int(chord[0]) + 12 + lift,
				"gain_db": -4.0,
				"pan": -0.25,
				"delay": 0.0,
			})
			notes.append({
				"instrument": "warm_keys",
				"midi": root + int(chord[2]) + 12 + lift,
				"gain_db": -5.5,
				"pan": 0.25,
				"delay": 0.035,
			})

		"backstab":
			if _backstab_cd > 0.0:
				return notes
			_backstab_cd = 0.35
			_idle_sec = 0.0
			_bump_combo(4)
			# Distinctive lush cascading resolution flourish
			notes.append({
				"instrument": "cello_bass",
				"midi": root + int(chord[0]) - 12,
				"gain_db": -3.0,
				"pan": 0.0,
				"delay": 0.0,
			})
			notes.append({
				"instrument": "warm_keys",
				"midi": root + int(chord[0]) + 12,
				"gain_db": -4.5,
				"pan": -0.28,
				"delay": 0.0,
			})
			notes.append({
				"instrument": "warm_keys",
				"midi": root + int(chord[2]) + 12,
				"gain_db": -5.0,
				"pan": 0.0,
				"delay": 0.045,
			})
			notes.append({
				"instrument": "warm_keys",
				"midi": root + int(chord[0]) + 24,
				"gain_db": -4.5,
				"pan": 0.28,
				"delay": 0.09,
			})

		"storm_pulse":
			var storm_motif := [int(chord[0]), int(chord[1]), int(chord[2]), int(chord[0]) + 12]
			var s_rel := int(storm_motif[_storm_step % storm_motif.size()])
			notes.append({
				"instrument": "pluck_koto",
				"midi": root + s_rel + 12,
				"gain_db": -7.5,
				"pan": -0.3 if (_storm_step % 2 == 0) else 0.3,
				"delay": 0.0,
			})
			_storm_step = (_storm_step + 1) % 8

		"enemy_killed":
			if _kill_cd > 0.0:
				return notes
			_kill_cd = 0.25
			_bump_combo(2)
			notes.append({
				"instrument": "warm_keys",
				"midi": root + int(chord[0]) + 12,
				"gain_db": -7.5,
				"pan": 0.0,
				"delay": 0.0,
			})

		"area_cleared":
			notes.append({
				"instrument": "cello_bass",
				"midi": root - 12,
				"gain_db": -3.5,
				"pan": 0.0,
				"delay": 0.0,
			})
			notes.append({
				"instrument": "warm_keys",
				"midi": root + 12,
				"gain_db": -4.5,
				"pan": -0.2,
				"delay": 0.02,
			})
			notes.append({
				"instrument": "warm_keys",
				"midi": root + int(chord[2]) + 12,
				"gain_db": -5.0,
				"pan": 0.2,
				"delay": 0.06,
			})
			notes.append({
				"instrument": "warm_keys",
				"midi": root + 24,
				"gain_db": -4.5,
				"pan": 0.0,
				"delay": 0.11,
			})

	return notes


func _bump_combo(weight: int) -> void:
	_combo_count = mini(24, _combo_count + weight)
	_combo_decay_sec = 4.2
