class_name Settings
extends RefCounted
## Per-device settings (graphics quality). Kept apart from the save: it belongs to this PC, not the explorer.

const PATH := "user://settings.cfg"

static func load_quality(path := PATH, adapter := "") -> Quality.Level:
	var cf := ConfigFile.new()
	if cf.load(path) == OK and cf.has_section_key("graphics", "quality"):
		var v := int(cf.get_value("graphics", "quality"))
		if v == Quality.Level.LOW or v == Quality.Level.HIGH:
			return v as Quality.Level
	return Quality.pick_auto(adapter)

static func save_quality(path: String, level: Quality.Level) -> void:
	var cf := ConfigFile.new()
	cf.load(path)
	cf.set_value("graphics", "quality", int(level))
	cf.save(path)
