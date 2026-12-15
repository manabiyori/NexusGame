class_name BuildGrid
extends RefCounted
## Where a piece goes when the player aims at `hit`: floors/roofs on 3m cells, walls on cell
## edges, small objects on a 0.5m grid. Floors line up with neighbouring floors.
## A piece is {"type": StringName, "pos": Vector3, "rot": int 0..3, "a": int 0..23 (15° steps; rot × 6
## unless placed freely)}. 自由置き (建築 free_place): small objects on a 0.25m grid, turned in 15°
## steps and lifted with Z/C; floors, walls and roofs always stay on the grid.
## Floor/stairs pos = cell centre at the floor's top; wall pos = edge midpoint at its foot;
## roof pos = cell centre at its foot (top of the walls).

const CELL := 3.0
const FLOOR_LIFT := 0.1
const STEP := 0.25
const FREE_STEP := 0.25
const LIFT_STEP := 0.25
const LIFT_MIN := -0.5
const LIFT_MAX := 3.0
const ANGLES := 24
const SLOPE_MAX := 1.2 ## m between the corners of a pen hut / tower
## Sides of a cell, by index: 0 -Z (the front at rot 0), 1 +X, 2 +Z, 3 -X.
const SIDES := [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]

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

## `free`: {"free": bool, "a": angle 0..23, "lift": m} (自由置き); only small things use it.
## Returns {"pos", "rot", "a"}.
static func snap(t: StringName, hit: Vector3, normal: Vector3, pieces: Array, height_fn: Callable, rot: int, free := {}) -> Dictionary:
	var s := _snap(t, hit, normal, pieces, height_fn, rot, free)
	if not s.has("a"):
		s["a"] = s["rot"] * 6
	return s

static func _snap(t: StringName, hit: Vector3, normal: Vector3, pieces: Array, height_fn: Callable, rot: int, free: Dictionary) -> Dictionary:
	var p := hit + normal * 0.05
	var c := _cell_center(p)
	match BuildCatalog.kind_of(t):
		&"floor", &"set":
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
	if free.get("free", false):
		var a: int = posmod(int(free.get("a", 0)), ANGLES)
		return {"pos": Vector3(snappedf(p.x, FREE_STEP), hit.y + float(free.get("lift", 0.0)), snappedf(p.z, FREE_STEP)), "rot": a / 6, "a": a}
	return {"pos": Vector3(snappedf(p.x, 0.5), hit.y, snappedf(p.z, 0.5)), "rot": rot}

## The next angle when Q is pressed: 15° in free mode, else the next 90°.
static func next_angle(a: int, free: bool) -> int:
	return posmod(a + 1, ANGLES) if free else posmod((a / 6 + 1) * 6, ANGLES)

## Z / C: lift by a quarter metre, kept in LIFT_MIN..LIFT_MAX.
static func step_lift(h: float, dir: int) -> float:
	return clampf(h + dir * LIFT_STEP, LIFT_MIN, LIFT_MAX)

static func angle_of(pc: Dictionary) -> int:
	return int(pc.get("a", int(pc.get("rot", 0)) * 6))

## Pen huts and towers need ground that is not too steep (corners within SLOPE_MAX).
static func slope_ok(t: StringName, pos: Vector3, height_fn: Callable) -> bool:
	var half: float = BuildCatalog.DATA.get(t, {}).get("half", 0.0)
	if half <= 0.0:
		return true
	var lo := INF
	var hi := -INF
	for o in [Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half), Vector2.ZERO]:
		var h: float = height_fn.call(pos.x + o.x, pos.z + o.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo <= SLOPE_MAX

## The ordinary pieces of a building set around cell centre `c` (a floor-snapped position).
## 小屋: one cell, the door on side `rot`. 広間: 2×2 cells from `c` toward +X/+Z, the door on the
## front side, a window opposite, a gable roof.
static func set_parts(t: StringName, c: Vector3, rot: int) -> Array:
	var cells := [c] if t == &"set_hut" else [c, c + Vector3(CELL, 0, 0), c + Vector3(0, 0, CELL), c + Vector3(CELL, 0, CELL)]
	var out := []
	for cell in cells:
		out.append({"type": &"floor", "pos": cell, "rot": 0, "a": 0})
	var edges := [] # [pos, side]
	for cell in cells:
		for i in 4:
			var other: Vector3 = cell + SIDES[i] * CELL
			if cells.any(func(q): return _same_cell(q, other)):
				continue
			edges.append([cell + SIDES[i] * CELL * 0.5, i])
	var front := posmod(rot, 4)
	var door_done := false
	var window_done := t == &"set_hut"
	for e in edges:
		var wt: StringName = &"wall"
		if e[1] == front and not door_done:
			wt = &"door_wall"
			door_done = true
		elif e[1] == (front + 2) % 4 and not window_done:
			wt = &"window_wall"
			window_done = true
		var r := 0 if e[1] % 2 == 0 else 1
		out.append({"type": wt, "pos": e[0], "rot": r, "a": r * 6})
	for cell in cells:
		var rr := rot
		if t == &"set_hall": # gable: each half rises toward the middle
			if front % 2 == 0:
				rr = 0 if cell.z < c.z + 0.1 else 2
			else:
				rr = 1 if cell.x < c.x + 0.1 else 3
		out.append({"type": &"roof", "pos": cell + Vector3(0, CELL, 0), "rot": rr, "a": rr * 6})
	return out

## "" when every part of a set is free, else why not.
static func set_blocked(parts: Array, pieces: Array) -> String:
	for p in parts:
		if occupied(p["type"], p["pos"], p["rot"], pieces):
			return "もう置いてある"
	return ""

## Small objects keep 1.0m apart (自由置き: 0.5m, or stacked 0.5m up). Big devices keep their
## footprint clear of every other object and of floors and walls (small things may stand on floors).
static func occupied(t: StringName, pos: Vector3, _rot: int, pieces: Array, free := false) -> bool:
	var kind := BuildCatalog.kind_of(t)
	for pc in pieces:
		var q: Vector3 = pc["pos"]
		var k := BuildCatalog.kind_of(pc["type"])
		var flat := Vector2(q.x - pos.x, q.z - pos.z).length()
		var dy := absf(q.y - pos.y)
		if kind == &"object" and k == &"object":
			var small := not BuildCatalog.is_big(t) and not BuildCatalog.is_big(pc["type"])
			var r := 0.5 if free and small else BuildCatalog.footprint(t) + BuildCatalog.footprint(pc["type"])
			var hy := (0.5 if free else 1.0) if small else 4.0
			if flat < r and dy < hy:
				return true
		elif kind == &"object" or k == &"object":
			var big: StringName = t if kind == &"object" else pc["type"]
			if BuildCatalog.is_big(big) and flat < BuildCatalog.footprint(big) + 0.5 and dy < 4.0:
				return true
		elif k == kind and q.distance_to(pos) < 0.1:
			return true
	return false

static func to_data(pieces: Array) -> Array:
	var out := []
	for pc in pieces:
		var a := angle_of(pc)
		out.append({"t": String(pc["type"]), "p": [pc["pos"].x, pc["pos"].y, pc["pos"].z], "r": a / 6, "a": a})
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
		if not (t is String and BuildCatalog.DATA.has(StringName(t))) or BuildCatalog.is_set(StringName(t)):
			continue
		if not (p is Array and p.size() == 3 and p.all(func(v): return v is float or v is int)):
			continue
		var rot := posmod(int(r), 4) if (r is int or r is float) else 0
		var a = d.get("a")
		var ang := int(a) if (a is int or a is float) and int(a) >= 0 and int(a) < ANGLES else rot * 6
		out.append({"type": StringName(t), "pos": Vector3(p[0], p[1], p[2]), "rot": ang / 6, "a": ang})
	return out
