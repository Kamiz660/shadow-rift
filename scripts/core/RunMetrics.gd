@tool
class_name RunMetrics
extends RefCounted

## Tracks run-level combat performance telemetry for the End-of-Level Results Screen:
## Time Taken, Attack Accuracy %, Rolling Peak DPS (2s window), Damage Taken,
## Backstabs, Dash Resets, Mark Pops, Enemies Defeated, and 1-5 Skull Threat Rating.

const DPS_WINDOW_SEC := 2.0

var elapsed_time: float = 0.0
var shots_fired: int = 0
var shots_landed: int = 0
var total_damage_dealt: float = 0.0
var highest_dps: float = 0.0
var damage_taken: float = 0.0
var backstabs: int = 0
var dash_resets: int = 0
var mark_pops: int = 0
var enemies_defeated: int = 0

var _dps_events: Array[Dictionary] = []


func reset() -> void:
	elapsed_time = 0.0
	shots_fired = 0
	shots_landed = 0
	total_damage_dealt = 0.0
	highest_dps = 0.0
	damage_taken = 0.0
	backstabs = 0
	dash_resets = 0
	mark_pops = 0
	enemies_defeated = 0
	_dps_events.clear()


func tick(delta: float) -> void:
	elapsed_time += maxf(0.0, delta)
	_prune_dps_window()


func record_shot_fired() -> void:
	shots_fired += 1


func record_shot_landed() -> void:
	shots_landed += 1


func record_damage_dealt(amount: float, is_backstab: bool = false) -> void:
	var dmg := maxf(0.0, amount)
	if dmg <= 0.0:
		return
	total_damage_dealt += dmg
	if is_backstab:
		backstabs += 1
	_dps_events.append({"t": elapsed_time, "amt": dmg})
	_prune_dps_window()
	var window_sum := 0.0
	for ev in _dps_events:
		window_sum += float(ev["amt"])
	var current_dps := window_sum / DPS_WINDOW_SEC
	highest_dps = maxf(highest_dps, current_dps)


func record_damage_taken(amount: float) -> void:
	damage_taken += maxf(0.0, amount)


func record_dash_reset() -> void:
	dash_resets += 1


func record_mark_pop() -> void:
	mark_pops += 1


func record_kill() -> void:
	enemies_defeated += 1


func get_accuracy_percent() -> float:
	if shots_fired <= 0:
		return 100.0 if enemies_defeated > 0 else 0.0
	return clampf((float(shots_landed) / float(shots_fired)) * 100.0, 0.0, 100.0)


func compute_threat_skulls(victory: bool) -> int:
	var score := 2 if victory else 1
	var acc := get_accuracy_percent()
	if acc >= 62.0:
		score += 1
	if victory and elapsed_time > 0.0 and elapsed_time <= 240.0:
		score += 1
	if (backstabs + dash_resets) >= 6:
		score += 1
	if victory and damage_taken <= 75.0:
		score += 1
	if highest_dps >= 90.0:
		score += 1
	var cap := 5 if victory else 3
	return clampi(score, 1, cap)


static func get_threat_title(skulls: int) -> String:
	match clampi(skulls, 1, 5):
		5: return "APEX PHANTOM"
		4: return "LETHAL OPERATIVE"
		3: return "RIFT EXECUTIONER"
		2: return "SHADOW STALKER"
		_: return "INITIATE"


static func format_time(sec: float) -> String:
	var s := maxf(0.0, sec)
	var mins := floori(s / 60.0)
	var rem := fmod(s, 60.0)
	return "%02d:%04.1f" % [mins, rem]


func to_summary(victory: bool) -> Dictionary:
	var skulls := compute_threat_skulls(victory)
	return {
		"victory": victory,
		"elapsed_time": elapsed_time,
		"time_text": format_time(elapsed_time),
		"accuracy_pct": get_accuracy_percent(),
		"shots_fired": shots_fired,
		"shots_landed": shots_landed,
		"highest_dps": highest_dps,
		"damage_taken": damage_taken,
		"backstabs": backstabs,
		"dash_resets": dash_resets,
		"mark_pops": mark_pops,
		"enemies_defeated": enemies_defeated,
		"skulls": skulls,
		"threat_title": get_threat_title(skulls),
	}


func _prune_dps_window() -> void:
	var cutoff := elapsed_time - DPS_WINDOW_SEC
	while not _dps_events.is_empty() and float(_dps_events[0]["t"]) < cutoff:
		_dps_events.pop_front()
