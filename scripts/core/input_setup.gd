extends Node
## Registers all input actions (keyboard/mouse + gamepad) at startup.

const ACTIONS := {
	"move_forward": [KEY_W, [JOY_AXIS_LEFT_Y, -1.0]],
	"move_back": [KEY_S, [JOY_AXIS_LEFT_Y, 1.0]],
	"move_left": [KEY_A, [JOY_AXIS_LEFT_X, -1.0]],
	"move_right": [KEY_D, [JOY_AXIS_LEFT_X, 1.0]],
	"sprint": [KEY_SHIFT, JOY_BUTTON_LEFT_STICK],
	"jump": [KEY_SPACE, JOY_BUTTON_A],
	"interact": [KEY_E, JOY_BUTTON_X],
	"toggle_map": [KEY_M, JOY_BUTTON_BACK],
	"toggle_journal": [KEY_TAB, JOY_BUTTON_Y],
	"pause": [KEY_ESCAPE, JOY_BUTTON_START],
}

func _enter_tree() -> void:
	register()

static func register() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		var key := InputEventKey.new()
		key.physical_keycode = ACTIONS[action][0]
		InputMap.action_add_event(action, key)
		var pad = ACTIONS[action][1]
		if pad is Array:
			var m := InputEventJoypadMotion.new()
			m.axis = pad[0]
			m.axis_value = pad[1]
			InputMap.action_add_event(action, m)
		else:
			var b := InputEventJoypadButton.new()
			b.button_index = pad
			InputMap.action_add_event(action, b)
