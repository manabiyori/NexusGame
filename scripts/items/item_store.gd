class_name ItemStore
extends RefCounted
## A plain stack of items (the shared contents of every storage chest).

signal changed

var items := {} ## StringName -> int

func count(id: StringName) -> int:
	return items.get(id, 0)

func add(id: StringName, n := 1) -> void:
	if n <= 0 or not ItemDB.has(id):
		return
	items[id] = count(id) + n
	changed.emit()

func take(id: StringName, n: int) -> int:
	var got := mini(n, count(id))
	if got <= 0:
		return 0
	items[id] = count(id) - got
	if items[id] <= 0:
		items.erase(id)
	changed.emit()
	return got

func to_dict() -> Dictionary:
	var out := {}
	for id in items:
		out[String(id)] = items[id]
	return out

func from_dict(d: Variant) -> void:
	items = {}
	if d is Dictionary:
		for k in d:
			var n = d[k]
			if ItemDB.has(StringName(k)) and (n is int or n is float) and n > 0:
				items[StringName(k)] = int(n)
	changed.emit()
