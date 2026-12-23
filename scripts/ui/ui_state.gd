class_name UiState
extends RefCounted
## Tracks open overlays (map, journal, pause). Mouse is free while any is open, captured otherwise.

static var _open := {}

static func set_overlay(who: Object, open: bool) -> void:
	if open:
		_open[who.get_instance_id()] = true
	else:
		_open.erase(who.get_instance_id())
	if not Mobile.capture_mouse():
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if not _open.is_empty() else Input.MOUSE_MODE_CAPTURED

static func any_open() -> bool:
	return not _open.is_empty()

## 開いている画面（スマホの「閉じる」ボタン用）。
static func open_objects() -> Array:
	var out := []
	for id in _open:
		var o := instance_from_id(id)
		if o != null:
			out.append(o)
	return out
