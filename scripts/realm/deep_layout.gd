class_name DeepLayout
extends RefCounted
## 深海領域 (4-7), fixed: the valley's sea floor (a height field), its three layers, the air domes,
## bubble pillars, currents, monsters, chests, finds, the door and 記憶の間. All positions are
## relative to the realm origin (the water's surface over 泡の祠 A). Pure data and maths.

const SURFACE := 0.0
## The hero's feet never rise above this: the head stays under the surface (no climbing out).
const CEIL_FEET := -2.2
## The rock around the valley rises almost to the surface (the valley is a closed trench).
const OUTSIDE_Y := -1.5
const WALL_RISE := 10.0 ## m from the valley's edge to the top of its wall
## The height field: 2 m cells over the box (X0, Z0) .. (X0 + (NX−1)·CELL, Z0 + (NZ−1)·CELL).
const CELL := 2.0
const X0 := -90.0
const Z0 := -80.0
const NX := 211
const NZ := 166
## Mesh pieces (by x): A, B, C and the hall. Hidden past RealmData.HIDE_FAR.
const SECTIONS := [[&"A", -90.0, 106.0], [&"B", 106.0, 196.0], [&"C", 196.0, 330.0]]

const DOME_R := 7.0
const SHRINES := [
	{"id": &"dome_a", "at": Vector3(0, -20, 0), "zone": &"A"},
	{"id": &"dome_b", "at": Vector3(176, -58, 104), "zone": &"B"},
]
const HALL := Vector3(290, -98, 200) ## 記憶の間: an air dome
const HALL_R := 26.0
const DOOR := Vector3(262, -98, 182) ## the round door without a key
const DOOR_R := 4.5
const DOOR_OPEN_TIME := 3.0
const BOSS_AT := Vector3(290, -98, 200)
const BIG_CHEST := Vector3(299, -98, 206) ## behind the guardian (a fragment, 第14片)
const ALTAR_STAND := Vector3(304, -98, 209)

const ZONE_NAMES := {&"A": "光の浅瀬", &"B": "青の回廊", &"C": "闇の底", &"H": "記憶の間"}
const TIER := {&"A": 5, &"B": 6, &"C": 6, &"H": 6}

## Bubble pillars: breath comes back inside (radius 2.5 m). The spring of B is a find as well.
const PILLAR_R := 2.5
const PILLARS := [Vector3(118, -30, 10), Vector3(150, -45, 55), Vector3(175, -55, 95),
	Vector3(195, -80, 120), Vector3(220, -92, 145), Vector3(240, -96, 165)]
## The main way through B and C (for the extra pillars of the water valve and the tests).
const MAIN_PATH := [Vector3(106, -27, 0), Vector3(118, -30, 10), Vector3(150, -45, 55), Vector3(175, -55, 95),
	Vector3(195, -80, 120), Vector3(220, -92, 145), Vector3(240, -96, 165), Vector3(262, -98, 182)]
const EXTRA_GAP := 20.0 ## the water valve (考古学 Lv9): a pillar about every 20 m along MAIN_PATH

## Currents (DeepCurrent): boxes along the valley pushing down it at 3 m/s.
const CURRENT_SPEED := 3.0
const CURRENT_SIZE := Vector3(12, 12, 25) ## across, up, along
const CURRENTS := [Vector3(130, -35, 25), Vector3(170, -52, 90)]

## Lighthouse corals of C (each a light seen 60 m off).
const BEACONS := [Vector3(200, -88, 125), Vector3(225, -96, 150), Vector3(245, -98, 170)]
const TOWER := Vector3(140, -40, 40) ## the sunken tower (the gate of the big dungeon)
const ARCH := Vector3(165, -48, 75)
const VALVE := Vector3(160, -48, 80) ## 水の弁 (考古学 Lv9)

## Monster groups: [id, zone, centre, [[species, offset], ...]].
const GROUPS := [
	[&"a1", &"A", Vector3(30, -22, 0), [[&"needlefin", Vector3(0, 0, 0)], [&"needlefin", Vector3(2, 0.6, 1.5)], [&"needlefin", Vector3(-1.5, -0.4, 2)]]],
	[&"a2", &"A", Vector3(70, -23, -20), [[&"needlefin", Vector3(0, 0, 0)], [&"needlefin", Vector3(2, 0.6, 1.5)], [&"needlefin", Vector3(-1.5, -0.4, 2)]]],
	[&"a3", &"A", Vector3(95, -23, 25), [[&"needlefin", Vector3(0, 0, 0)], [&"needlefin", Vector3(2, 0.6, 1.5)], [&"needlefin", Vector3(-1.5, -0.4, 2)]]],
	[&"b1", &"B", Vector3(140, -34, 30), [[&"needlefin", Vector3(0, 0, 0)], [&"needlefin", Vector3(2, 0.6, 1.5)], [&"needlefin", Vector3(-1.5, -0.4, 2)]]],
	[&"b2", &"B", Vector3(150, -40, 55), [[&"lanternjaw", Vector3(0, 0, 0)]]],
	[&"b3", &"B", Vector3(160, -50, 70), [[&"whorlshell", Vector3(0, 0, 0)]]],
	[&"b4", &"B", Vector3(170, -49, 88), [[&"needlefin", Vector3(0, 0, 0)], [&"needlefin", Vector3(2, 0.6, 1.5)], [&"lanternjaw", Vector3(-2.5, 0, 2.5)]]],
	[&"c1", &"C", Vector3(205, -84, 130), [[&"lanternjaw", Vector3(0, 0, 0)]]],
	[&"c2", &"C", Vector3(230, -92, 155), [[&"lanternjaw", Vector3(0, 0, 0)]]],
	[&"c3", &"C", Vector3(215, -92, 140), [[&"whorlshell", Vector3(0, 0, 0)]]],
	[&"c4", &"C", Vector3(235, -97, 165), [[&"whorlshell", Vector3(0, 0, 0)]]],
	[&"c5", &"C", Vector3(248, -98, 170), [[&"whorlshell", Vector3(0, 0, 0)]]],
	[&"c6", &"C", Vector3(225, -84, 150), [[&"needlefin", Vector3(0, 0, 0)], [&"needlefin", Vector3(2, 0.6, 1.5)], [&"needlefin", Vector3(-1.5, -0.4, 2)]]],
]
const SWIM_FENCE := 25.8 ## a swimmer's leash 24 m (RealmSpawner takes 1.8 off)
const WALK_FENCE := 10.0

## Chests: id, at (on the floor), big. ch_b3 is tucked behind the sunken tower.
const CHESTS := [
	{"id": &"ch_a1", "at": Vector2(40, -30)}, {"id": &"ch_a2", "at": Vector2(85, 35)},
	{"id": &"ch_b1", "at": Vector2(147, 62)}, {"id": &"ch_b2", "at": Vector2(172, 92)}, {"id": &"ch_b3", "at": Vector2(134, 47)},
	{"id": &"ch_c1", "at": Vector2(208, 128)}, {"id": &"ch_c2", "at": Vector2(238, 160)},
	{"id": &"boss", "at": Vector2(299, 206), "big": true},
]
## Finds (RealmFinds ids) on the floor.
const FINDS := [
	{"id": &"deep_lampcoral", "at": Vector2(60, 10)}, {"id": &"deep_kelp", "at": Vector2(-40, 25)},
	{"id": &"deep_bubblespring", "at": Vector2(150, 55)}, {"id": &"deep_waterclock", "at": Vector2(165, 75)},
	{"id": &"deep_whorlhill", "at": Vector2(222, 140)}, {"id": &"deep_altar", "at": Vector2(254, 175)},
]

# --- the shape of the valley -------------------------------------------------------------------

## A rounded rectangle's signed distance (negative inside).
static func _rr(x: float, z: float, c: Vector2, h: Vector2, r: float) -> float:
	var q := Vector2(absf(x - c.x), absf(z - c.y)) - h + Vector2(r, r)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - r

## A capsule's signed distance and how far along it (0..1).
static func _cap(x: float, z: float, a: Vector2, b: Vector2, r: float) -> Vector2:
	var p := Vector2(x, z)
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return Vector2(p.distance_to(a + ab * t) - r, t)

const B_A := Vector2(104, 0)
const B_B := Vector2(186, 114)
const C_START := Vector2(182, 108)

static func _noise(x: float, z: float) -> float:
	return (sin(x * 0.11 + z * 0.07) * 0.5 + sin(x * 0.043 - z * 0.13 + 1.7) * 0.35 + sin((x + z) * 0.21) * 0.15)

## Signed distance to the valley's open water (negative inside) — the union of its parts.
static func inside(x: float, z: float) -> float:
	var d := _rr(x, z, Vector2(20, 0), Vector2(90, 60), 20.0)
	d = minf(d, _cap(x, z, B_A, B_B, 26.0).x)
	d = minf(d, _rr(x, z, Vector2(222, 145), Vector2(50, 48), 18.0))
	d = minf(d, _cap(x, z, Vector2(250, 170), Vector2(284, 196), 8.0).x)
	d = minf(d, Vector2(x - HALL.x, z - HALL.z).length() - (HALL_R + 4.0))
	return d

## The floor of the open water at (x, z), before the walls (the blend of the parts it lies in).
static func _floor_in(x: float, z: float) -> float:
	var n := _noise(x, z)
	var parts := []
	var da := _rr(x, z, Vector2(20, 0), Vector2(90, 60), 20.0)
	parts.append([da, lerpf(-19.0, -27.0, clampf((x + 60.0) / 166.0, 0.0, 1.0)) + n * 1.4])
	var cb := _cap(x, z, B_A, B_B, 26.0)
	var dc := _rr(x, z, Vector2(222, 145), Vector2(50, 48), 18.0)
	parts.append([cb.x, lerpf(-27.0, -60.0, cb.y) + n * 1.4, smoothstep(-6.0, 6.0, dc)]) # B gives way to C
	# C: a steep drop off the end of the corridor, then the dark basin deepening to −98
	var dd := Vector2(x, z).distance_to(C_START)
	parts.append([dc, lerpf(-60.0, -88.0, smoothstep(0.0, 24.0, dd)) - 10.0 * clampf((dd - 24.0) / 70.0, 0.0, 1.0) + n * 1.0])
	var dp := minf(_cap(x, z, Vector2(250, 170), Vector2(284, 196), 8.0).x, Vector2(x - HALL.x, z - HALL.z).length() - (HALL_R + 4.0))
	parts.append([dp, -98.0])
	var w_sum := 0.0
	var f_sum := 0.0
	var best := INF
	var best_f := 0.0
	for p in parts:
		var w := smoothstep(6.0, -6.0, float(p[0])) * (float(p[2]) if p.size() > 2 else 1.0)
		w_sum += w
		f_sum += w * float(p[1])
		if float(p[0]) < best:
			best = p[0]
			best_f = p[1]
	var f := f_sum / w_sum if w_sum > 0.001 else best_f
	# flat pads under the domes, the door and the hall
	for s in SHRINES:
		var at: Vector3 = s["at"]
		f = lerpf(at.y, f, smoothstep(DOME_R + 3.0, DOME_R + 9.0, Vector2(x - at.x, z - at.z).length()))
	f = lerpf(-98.0, f, smoothstep(10.0, 16.0, Vector2(x - DOOR.x, z - DOOR.z).length()))
	return maxf(f, -99.5)

## The sea floor (and the walls of the valley) at (x, z).
static func floor_y(x: float, z: float) -> float:
	var d := inside(x, z)
	var f := _floor_in(x, z)
	if d <= 0.0:
		return f
	var k := smoothstep(0.0, WALL_RISE, d)
	var rock := sin(x * 0.37 + z * 0.23) * 1.2 + sin(z * 0.51 - x * 0.19) * 0.9
	return minf(lerpf(f, OUTSIDE_Y, k) + rock * k * (1.0 - k) * 4.0, OUTSIDE_Y)

## The heights of the field, row by row (z), NX × NZ.
static func heights() -> PackedFloat32Array:
	var h := PackedFloat32Array()
	h.resize(NX * NZ)
	for j in NZ:
		for i in NX:
			h[j * NX + i] = floor_y(X0 + i * CELL, Z0 + j * CELL)
	return h

# --- parts and places --------------------------------------------------------------------------

## The part of the realm at `lp`: A, B, C, or H (inside 記憶の間).
static func zone_at(lp: Vector3) -> StringName:
	if Vector2(lp.x - HALL.x, lp.z - HALL.z).length() < HALL_R and lp.y < HALL.y + HALL_R:
		return &"H"
	if lp.y < -58.0 and (_rr(lp.x, lp.z, Vector2(222, 145), Vector2(50, 48), 18.0) < 2.0 or _cap(lp.x, lp.z, Vector2(250, 170), Vector2(284, 196), 8.0).x < 2.0):
		return &"C"
	if lp.x >= 106.0:
		return &"B"
	return &"A"

static func zone_name(z: StringName) -> String:
	return ZONE_NAMES.get(z, "")

static func tier(z: StringName) -> int:
	return TIER.get(z, 6)

static func shrine(id: StringName) -> Dictionary:
	for s in SHRINES:
		if s["id"] == id:
			return s
	return {}

static func shrines() -> Array:
	return SHRINES.map(func(s): return s["id"])

static func chest_ids() -> Array:
	return CHESTS.map(func(c): return c["id"])

static func chest(id: StringName) -> Dictionary:
	for c in CHESTS:
		if c["id"] == id:
			return c
	return {}

static func chest_at(c: Dictionary) -> Vector3:
	var a: Vector2 = c["at"]
	return Vector3(a.x, floor_y(a.x, a.y), a.y)

static func find_ids() -> Array:
	return FINDS.map(func(f): return f["id"])

static func find_at(id: StringName) -> Vector3:
	for f in FINDS:
		if f["id"] == id:
			var a: Vector2 = f["at"]
			return Vector3(a.x, floor_y(a.x, a.y), a.y)
	return Vector3.ZERO

## Inside an air dome (a shrine or 記憶の間): no water, the hero walks.
static func dome_at(lp: Vector3) -> StringName:
	for s in SHRINES:
		if lp.distance_to(s["at"]) < DOME_R:
			return s["id"]
	if lp.distance_to(HALL) < HALL_R:
		return &"hall"
	return &""

## The bubble pillars standing (with the water valve's extra ones when it is turned).
static func pillars(valve_on: bool) -> Array:
	var out: Array = PILLARS.duplicate()
	if valve_on:
		out.append_array(extra_pillars())
	return out

## The water valve's pillars: along MAIN_PATH, filling each stretch to about every EXTRA_GAP m.
static func extra_pillars() -> Array:
	var out := []
	for i in MAIN_PATH.size() - 1:
		var a: Vector3 = MAIN_PATH[i]
		var b: Vector3 = MAIN_PATH[i + 1]
		var n := int(floor(Vector2(b.x - a.x, b.z - a.z).length() / EXTRA_GAP))
		for k in range(1, n + 1):
			var p := a.lerp(b, float(k) / float(n + 1))
			p.y = floor_y(p.x, p.z) + 1.0
			out.append(p)
	return out

## True inside a pillar's column (from its foot to 30 m up).
static func in_pillar(lp: Vector3, list: Array) -> bool:
	for p in list:
		var q: Vector3 = p
		if Vector2(lp.x - q.x, lp.z - q.z).length() < PILLAR_R and lp.y > floor_y(q.x, q.z) - 1.0 and lp.y < floor_y(q.x, q.z) + 30.0:
			return true
	return false

## The way the currents push: down the corridor of B.
static func current_dir() -> Vector3:
	var d := B_B - B_A
	return Vector3(d.x, 0, d.y).normalized()

## The centre of current `i` (its box stands on the floor).
static func current_at(i: int) -> Vector3:
	var c: Vector3 = CURRENTS[i]
	return Vector3(c.x, floor_y(c.x, c.z) + CURRENT_SIZE.y * 0.5 + 0.5, c.z)

## The push of the currents at `lp` (m/s), zero outside them.
static func current_push(lp: Vector3) -> Vector3:
	var dir := current_dir()
	var side := Vector3(dir.z, 0, -dir.x)
	for i in CURRENTS.size():
		var v := lp - current_at(i)
		if absf(v.dot(side)) < CURRENT_SIZE.x * 0.5 and absf(v.y) < CURRENT_SIZE.y * 0.5 and absf(v.dot(dir)) < CURRENT_SIZE.z * 0.5:
			return dir * CURRENT_SPEED
	return Vector3.ZERO

## Monster spots of group `g` ({sp, guard, at, fence}, at relative to the origin), kept off the floor.
static func monster_spots(g: Array) -> Array:
	var out := []
	for s in g[3]:
		var sp: StringName = s[0]
		var at: Vector3 = g[2] + s[1]
		var fl := floor_y(at.x, at.z)
		var swim := sp != &"whorlshell"
		at.y = maxf(at.y, fl + 1.5) if swim else fl + 0.3
		out.append({"sp": sp, "guard": false, "at": at, "fence": SWIM_FENCE if swim else WALK_FENCE})
	return out

## Air domes a swimmer keeps out of (the bubble shrines and 記憶の間): [[centre (local), radius], ...].
static func keep_out() -> Array:
	var out := []
	for s in SHRINES:
		out.append([s["at"], DOME_R])
	out.append([HALL, HALL_R])
	return out

## Monsters that may be alive at once in the deep (of RealmData.MAX_ALIVE).
const MAX_SWIMMERS := 8
