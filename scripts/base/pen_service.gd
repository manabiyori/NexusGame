class_name PenService
extends RefCounted
## The window onto the kept creatures (4-3), for other parts of the game and for 4-4: read
## them, add or let one go, and hear when that happens. Like HistoryService: reads, commands
## and signals; the numbers live in BaseState.

signal tamed(rec: Dictionary)
signal released(rec: Dictionary)
signal harvested(species: StringName, n: int)

var state: BaseState

func _init(s: BaseState) -> void:
	state = s
	s.tamed.connect(func(r): tamed.emit(r))
	s.released.connect(func(r): released.emit(r))
	s.harvested.connect(func(sp, n): harvested.emit(sp, n))

## Every kept creature (copies), in pens and waiting for one.
func creatures() -> Array:
	return state.all_creatures().map(func(c): return c.duplicate(true))

func count(species: StringName) -> int:
	return state.all_creatures().filter(func(c): return c["sp"] == species).size()

func avg_bond(species: StringName) -> float:
	var list := state.all_creatures().filter(func(c): return c["sp"] == species)
	if list.is_empty():
		return 0.0
	var sum := 0.0
	for c in list:
		sum += c["bond"]
	return sum / list.size()

func capacity() -> int:
	return state.capacity()

## Adds a creature from a record ({"sp", "tier", "rare", "traits"}). False when no pen has room.
func add_creature(rec: Dictionary) -> bool:
	var t = rec.get("traits", {})
	return not state.add_creature(StringName(rec.get("sp", "")), int(rec.get("tier", 1)), rec.get("rare", false) == true, t if t is Dictionary else {}).is_empty()

func release(id: int) -> bool:
	return state.release(id)
