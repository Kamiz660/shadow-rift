@tool
class_name SaveSystem
extends RefCounted

## Persists Ultimate charge across death/relaunch and saves user/dev settings.

const DEFAULT_SAVE_PATH := "user://save_state.cfg"


static func save_ult_charge(charge: float, path: String = DEFAULT_SAVE_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("progression", "ult_charge", maxf(0.0, charge))
	return cfg.save(path)


static func load_ult_charge(path: String = DEFAULT_SAVE_PATH) -> float:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return 0.0
	return maxf(0.0, float(cfg.get_value("progression", "ult_charge", 0.0)))


static func save_has_played(played: bool, path: String = DEFAULT_SAVE_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value("progression", "has_played", played)
	return cfg.save(path)


static func load_has_played(path: String = DEFAULT_SAVE_PATH) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	return bool(cfg.get_value("progression", "has_played", false))


static func save_settings(settings: Dictionary, path: String = DEFAULT_SAVE_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.load(path)
	for key in settings.keys():
		cfg.set_value("settings", str(key), settings[key])
	return cfg.save(path)


static func load_settings(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return {}
	if not cfg.has_section("settings"):
		return {}
	var out: Dictionary = {}
	for key in cfg.get_section_keys("settings"):
		out[key] = cfg.get_value("settings", key)
	return out
