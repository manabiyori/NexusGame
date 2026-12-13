class_name DungeonLayout
extends RefCounted
## Rooms on a grid, joined into a tree by corridors; one tree per floor. Deterministic from a seed.
## Each room: {"cell": Vector2i, "kind": StringName}. Kinds: start (floor 0 entrance),
## entry (arrival from the stairs above), stairs (down to the next floor), goal (last floor's
## end: the chest of a small dungeon or the boss of a big one), treasure (a side chest), room.
## Each floor: {"rooms": Array, "links": Array[Vector2i] (room index pairs)}.

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const MAX_SPAN := 4 ## cells from the floor's first room

var floors: Array = []

static func generate(seed: int, rooms_per_floor: int, floor_count: int) -> DungeonLayout:
	var d := DungeonLayout.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for f in floor_count:
		d.floors.append(_floor(rng, rooms_per_floor, f, f == floor_count - 1))
	return d

static func _floor(rng: RandomNumberGenerator, count: int, f: int, last: bool) -> Dictionary:
	var rooms: Array = [{"cell": Vector2i.ZERO, "kind": &"start" if f == 0 else &"entry"}]
	var links: Array = []
	var taken := {Vector2i.ZERO: 0}
	var guard := 0
	while rooms.size() < count and guard < 5000:
		guard += 1
		# Favour growing from recent rooms: long winding paths rather than a blob.
		var from := rng.randi_range(maxi(0, rooms.size() - 3), rooms.size() - 1) if rng.randf() < 0.65 \
			else rng.randi_range(0, rooms.size() - 1)
		var c: Vector2i = rooms[from]["cell"] + DIRS[rng.randi_range(0, 3)]
		if taken.has(c) or absi(c.x) > MAX_SPAN or absi(c.y) > MAX_SPAN:
			continue
		taken[c] = rooms.size()
		rooms.append({"cell": c, "kind": &"room"})
		links.append(Vector2i(from, rooms.size() - 1))
	var depth := _depths(rooms.size(), links)
	var far := 0
	for i in rooms.size():
		if depth[i] > depth[far]:
			far = i
	rooms[far]["kind"] = &"goal" if last else &"stairs"
	# A side chest in the deepest dead end that is not on the main path.
	if rooms.size() >= 5:
		var degree := {}
		for l in links:
			degree[l.x] = degree.get(l.x, 0) + 1
			degree[l.y] = degree.get(l.y, 0) + 1
		var best := -1
		for i in range(1, rooms.size()):
			if i != far and degree.get(i, 0) == 1 and (best < 0 or depth[i] > depth[best]):
				best = i
		if best < 0:
			for i in range(1, rooms.size()):
				if i != far and (best < 0 or depth[i] > depth[best]):
					best = i
		if best > 0:
			rooms[best]["kind"] = &"treasure"
	return {"rooms": rooms, "links": links}

static func _depths(n: int, links: Array) -> Array:
	var depth := []
	depth.resize(n)
	depth.fill(-1)
	depth[0] = 0
	var q := [0]
	while not q.is_empty():
		var a: int = q.pop_front()
		for l in links:
			var b := -1
			if l.x == a:
				b = l.y
			elif l.y == a:
				b = l.x
			if b >= 0 and depth[b] < 0:
				depth[b] = depth[a] + 1
				q.append(b)
	return depth

## Index of the first room of `kind` on floor `f`, or -1.
func find(f: int, kind: StringName) -> int:
	var rooms: Array = floors[f]["rooms"]
	for i in rooms.size():
		if rooms[i]["kind"] == kind:
			return i
	return -1

## Room indices linked to room `i` on floor `f`.
func neighbours(f: int, i: int) -> Array:
	var out := []
	for l in floors[f]["links"]:
		if l.x == i:
			out.append(l.y)
		elif l.y == i:
			out.append(l.x)
	return out
