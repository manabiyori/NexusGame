class_name DiscoveryService
extends Node
## The single gateway for registering discoveries. UI and world code talk only to this.
## Phase 1 uses LocalDiscoveryService; a server-backed service can replace it later (shared world).

signal discovered(def: DiscoveryDef)

const DATA_DIR := "res://data/discoveries"

var _defs: Array[DiscoveryDef] = []
var _by_id := {}
## id -> unix time of discovery (the seed of the "world history")
var _found := {}
var _order: Array[StringName] = []

func _init() -> void:
	_load_defs()

func _load_defs() -> void:
	var files := DirAccess.get_files_at(DATA_DIR)
	files.sort()
	for f in files:
		var name := f.trim_suffix(".remap")
		if not name.ends_with(".tres"):
			continue
		var d: DiscoveryDef = load(DATA_DIR + "/" + name)
		if d:
			_defs.append(d)
			_by_id[d.id] = d

## Returns true only the first time a known id is registered.
func register(id: StringName) -> bool:
	if not _by_id.has(id) or _found.has(id):
		return false
	_found[id] = int(Time.get_unix_time_from_system())
	_order.append(id)
	discovered.emit(_by_id[id])
	return true

func is_discovered(id: StringName) -> bool:
	return _found.has(id)

## Unix time of the discovery (0 when unknown or not found). Read only.
func found_at(id: StringName) -> int:
	return _found.get(id, 0)

func discovered_ids() -> Array[StringName]:
	return _order.duplicate()

func all_defs() -> Array[DiscoveryDef]:
	return _defs

func get_def(id: StringName) -> DiscoveryDef:
	return _by_id.get(id)

func count() -> int:
	return _found.size()

func total() -> int:
	return _defs.size()
