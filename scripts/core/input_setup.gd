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
	"attack": [[&"mouse", MOUSE_BUTTON_LEFT], JOY_BUTTON_RIGHT_SHOULDER],
	"dodge": [[&"mouse", MOUSE_BUTTON_RIGHT], JOY_BUTTON_B],
	"quick_heal": [KEY_R, JOY_BUTTON_LEFT_SHOULDER],
	"inventory": [KEY_I, JOY_BUTTON_DPAD_DOWN],
	"build": [KEY_B, JOY_BUTTON_DPAD_UP],
	"rotate_piece": [KEY_Q, JOY_BUTTON_DPAD_LEFT],
	"remove_piece": [KEY_X, JOY_BUTTON_DPAD_RIGHT],
	"skill_1": [KEY_1, JOY_BUTTON_RIGHT_STICK],
	"skill_2": [KEY_2, [JOY_AXIS_TRIGGER_LEFT, 1.0]],
	"skill_3": [KEY_3, [JOY_AXIS_TRIGGER_RIGHT, 1.0]],
	"skills": [KEY_K],
	"guard": [KEY_F],
	"journey": [KEY_J],
	"call_horse": [KEY_H],
	"studies": [KEY_L],
	"tool_next": [KEY_T],
	"tool_use": [KEY_G],
	# 4-3: only while building (BuildSystem reads them in build mode)
	"build_category": [KEY_N],
	"build_free": [KEY_V],
	"build_down": [KEY_Z],
	"build_up": [KEY_C],
}

func _enter_tree() -> void:
	register()
	Mobile.setup(get_tree().root)
	BootTrace.mark("boot")

static func register() -> void:
	for action in ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		var first = ACTIONS[action][0]
		if first is Array: # [&"mouse", button]
			var mb := InputEventMouseButton.new()
			mb.button_index = first[1]
			InputMap.action_add_event(action, mb)
		else:
			var key := InputEventKey.new()
			key.physical_keycode = first
			InputMap.action_add_event(action, key)
		if ACTIONS[action].size() < 2:
			continue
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
