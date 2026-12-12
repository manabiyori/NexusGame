class_name UiState
extends RefCounted
## Tracks open overlays (map, journal, pause). Mouse is free while any is open, captured otherwise.

static var _open := {}

static func set_overlay(who: Object, open: bool) -> void:
	if open:
		_open[who.get_instance_id()] = true
	else:
		_open.erase(who.get_instance_id())
	if OS.get_cmdline_user_args().has("--no-capture"):
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if not _open.is_empty() else Input.MOUSE_MODE_CAPTURED

static func any_open() -> bool:
	return not _open.is_empty()
