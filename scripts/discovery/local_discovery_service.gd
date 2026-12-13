class_name LocalDiscoveryService
extends DiscoveryService
## Stores discoveries (and other systems' save data in `extra`) as JSON on this PC.

const VERSION := 1

var save_path: String
## Save slots for other systems (map, player position, time of day, ...).
var extra := {}

func _init(p_save_path := "user://save.json") -> void:
	super()
	save_path = p_save_path
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save="): # dev runs keep the player's real save untouched
			save_path = "user://%s.json" % a.substr(7).validate_filename()

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

func load_state() -> void:
	_found.clear()
	_order.clear()
	extra = {}
	if not FileAccess.file_exists(save_path):
		return
	var text := FileAccess.get_file_as_string(save_path)
	var data = JSON.parse_string(text)
	if not (data is Dictionary) or not (data.get("discovered") is Array):
		push_warning("Save file unreadable; starting fresh. Backed up to .bak")
		DirAccess.rename_absolute(ProjectSettings.globalize_path(save_path), ProjectSettings.globalize_path(save_path + ".bak"))
		return
	for e in data["discovered"]:
		if e is Dictionary and _by_id.has(StringName(e.get("id", ""))):
			var id := StringName(e["id"])
			if not _found.has(id):
				_found[id] = int(e.get("time", 0))
				_order.append(id)
	if data.get("extra") is Dictionary:
		extra = data["extra"]

func save_state() -> void:
	var list := []
	for id in _order:
		list.append({"id": String(id), "time": _found[id]})
	var data := {"version": VERSION, "discovered": list, "extra": extra}
	var tmp := save_path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Cannot write save: %s" % tmp)
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(save_path))

func reset() -> void:
	_found.clear()
	_order.clear()
	extra = {}
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
