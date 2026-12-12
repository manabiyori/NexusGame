class_name BuildGrid
extends RefCounted
## Where a piece goes when the player aims at `hit`: floors/roofs on 3m cells, walls on cell
## edges, small objects on a 0.5m grid. Floors line up with neighbouring floors.
## A piece is {"type": StringName, "pos": Vector3, "rot": int 0..3}.
## Floor/stairs pos = cell centre at the floor's top; wall pos = edge midpoint at its foot;
## roof pos = cell centre at its foot (top of the walls).

const CELL := 3.0
const FLOOR_LIFT := 0.1
const STEP := 0.25

static func _cell_center(p: Vector3) -> Vector3:
	return Vector3(floorf(p.x / CELL) * CELL + CELL * 0.5, 0, floorf(p.z / CELL) * CELL + CELL * 0.5)

static func _ground_y(c: Vector3, height_fn: Callable) -> float:
	var h := -INF
	for o in [Vector2(0, 0), Vector2(-1.3, -1.3), Vector2(1.3, -1.3), Vector2(-1.3, 1.3), Vector2(1.3, 1.3)]:
		h = maxf(h, height_fn.call(c.x + o.x, c.z + o.y))
	return ceilf(h / STEP) * STEP + FLOOR_LIFT

static func _same_cell(a: Vector3, b: Vector3) -> bool:
	return absf(a.x - b.x) < 0.1 and absf(a.z - b.z) < 0.1

static func _floor_in(c: Vector3, pieces: Array, near_y := INF) -> Variant:
	var best = null
	for pc in pieces:
		if BuildCatalog.kind_of(pc["type"]) == &"floor" and _same_cell(pc["pos"], c):
			if near_y == INF or best == null or absf(pc["pos"].y - near_y) < absf(best["pos"].y - near_y):
				best = pc
	return best

## `level_y` from what is under the aim: on top of something built, or the ground, or a neighbour floor.
static func _level(c: Vector3, p: Vector3, pieces: Array, height_fn: Callable) -> float:
	var ground := _ground_y(c, height_fn)
	if p.y > ground + 0.5:
		return snappedf(p.y, STEP)
	var y := ground
	var best_d := 2.0
	for pc in pieces:
		if BuildCatalog.kind_of(pc["type"]) != &"floor":
			continue
		var q: Vector3 = pc["pos"]
		if absf(q.x - c.x) <= CELL + 0.1 and absf(q.z - c.z) <= CELL + 0.1 and absf(q.y - ground) < best_d:
			best_d = absf(q.y - ground)
			y = q.y
	return y

static func snap(t: StringName, hit: Vector3, normal: Vector3, pieces: Array, height_fn: Callable, rot: int) -> Dictionary:
	var p := hit + normal * 0.05
	var c := _cell_center(p)
	match BuildCatalog.kind_of(t):
		&"floor":
			c.y = _level(c, p, pieces, height_fn)
			return {"pos": c, "rot": rot}
		&"wall":
			var dx := p.x - c.x
			var dz := p.z - c.z
			var pos := c
			var r := 0
			var other := c
			if absf(dz) >= absf(dx):
				pos.z += signf(dz) * CELL * 0.5
				other.z += signf(dz) * CELL
			else:
				pos.x += signf(dx) * CELL * 0.5
				other.x += signf(dx) * CELL
				r = 1
			var f = _floor_in(c, pieces, p.y)
			if f == null:
				f = _floor_in(other, pieces, p.y)
			pos.y = f["pos"].y if f != null else _level(c, p, [], height_fn)
			return {"pos": pos, "rot": r}
		&"roof":
			var f = _floor_in(c, pieces, p.y)
			if f != null:
				c.y = f["pos"].y + CELL
			else:
				c.y = _level(c, p, [], height_fn)
				for pc in pieces:
					if BuildCatalog.kind_of(pc["type"]) == &"wall" and Vector2(pc["pos"].x - c.x, pc["pos"].z - c.z).length() < CELL * 0.6:
						c.y = pc["pos"].y + CELL
			return {"pos": c, "rot": rot}
	return {"pos": Vector3(snappedf(p.x, 0.5), hit.y, snappedf(p.z, 0.5)), "rot": rot}

static func occupied(t: StringName, pos: Vector3, _rot: int, pieces: Array) -> bool:
	var kind := BuildCatalog.kind_of(t)
	for pc in pieces:
		var q: Vector3 = pc["pos"]
		var k := BuildCatalog.kind_of(pc["type"])
		if kind == &"object" or k == &"object":
			if kind == k and Vector2(q.x - pos.x, q.z - pos.z).length() < 1.0 and absf(q.y - pos.y) < 1.0:
				return true
		elif k == kind and q.distance_to(pos) < 0.1:
			return true
	return false

static func to_data(pieces: Array) -> Array:
	var out := []
	for pc in pieces:
		out.append({"t": String(pc["type"]), "p": [pc["pos"].x, pc["pos"].y, pc["pos"].z], "r": pc["rot"]})
	return out

static func from_data(data: Variant) -> Array:
	var out := []
	if not data is Array:
		return out
	for d in data:
		if not d is Dictionary:
			continue
		var t = d.get("t")
		var p = d.get("p")
		var r = d.get("r")
		if not (t is String and BuildCatalog.DATA.has(StringName(t))):
			continue
		if not (p is Array and p.size() == 3 and p.all(func(v): return v is float or v is int)):
			continue
		out.append({"type": StringName(t), "pos": Vector3(p[0], p[1], p[2]), "rot": int(r) % 4 if (r is int or r is float) else 0})
	return out
