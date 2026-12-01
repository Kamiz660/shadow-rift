class_name ControlsConfig
extends RefCounted

## Central input action definitions and default bindings.
## Ensures bindings exist at runtime even outside MCP setup.

const ACTIONS := {
	"move_up": [{"type": "key", "code": KEY_W}],
	"move_down": [{"type": "key", "code": KEY_S}],
	"move_left": [{"type": "key", "code": KEY_A}],
	"move_right": [{"type": "key", "code": KEY_D}],
	"attack": [{"type": "mouse", "button": MOUSE_BUTTON_LEFT}],
	"skill_1": [{"type": "key", "code": KEY_Q}],
	"skill_2": [{"type": "key", "code": KEY_E}],
	"skill_3": [{"type": "key", "code": KEY_SPACE}, {"type": "key", "code": KEY_SHIFT}],
	"ult": [{"type": "key", "code": KEY_R}],
	"pause": [{"type": "key", "code": KEY_ESCAPE}],
}


static func ensure_actions_registered() -> void:
	for action_name in ACTIONS.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name, 0.25)
		var existing := InputMap.action_get_events(action_name)
		if existing.is_empty():
			for spec in ACTIONS[action_name]:
				if spec["type"] == "key":
					var ev := InputEventKey.new()
					ev.physical_keycode = spec["code"]
					InputMap.action_add_event(action_name, ev)
				elif spec["type"] == "mouse":
					var mev := InputEventMouseButton.new()
					mev.button_index = spec["button"]
					InputMap.action_add_event(action_name, mev)
