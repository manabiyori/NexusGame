extends Node
## Dev helper: --press=action@start-end,... holds input actions during time windows.
## Example: --press=move_forward@0.5-6,sprint@2-5,jump@3-3.1

var _plan: Array = []
var _t := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--press="):
			for part in a.substr(8).split(","):
				var p := part.split("@")
				var r := p[1].split("-")
				_plan.append([p[0], r[0].to_float(), r[1].to_float(), false])
	process_mode = Node.PROCESS_MODE_ALWAYS # keep driving menus while the game is paused
	set_process(not _plan.is_empty())

func _process(delta: float) -> void:
	if DevCapture.world_loading(get_tree()):
		return # 世界ができてから数える
	_t += delta
	for e in _plan:
		var on: bool = _t >= e[1] and _t < e[2]
		if on != e[3]:
			e[3] = on
			# Sent as an input event so menus (focus, buttons) react as well as polled actions.
			var ev := InputEventAction.new()
			ev.action = e[0]
			ev.pressed = on
			Input.parse_input_event(ev)
