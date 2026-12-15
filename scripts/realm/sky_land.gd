class_name SkyLand
extends RefCounted
## 天原 (4-5): the one great land of 浮遊大陸, with the islands circling it. Pure numbers: the
## outline, the ground height, the four parts (空の森・風草の原・雲見の丘・古の空都), and where the
## camps, chests, finds and the gate of the sky dungeon stand. Positions are relative to the realm
## origin (like SkyLayout). SkyContinent builds what is seen from these; tests check them.
##
## The land leans a little: its south rim (toward the first islands) is lower than its north rim
## (toward 灯の頂), so the climb from 雲のきざはし and the glide down from 灯の頂 both meet it.

const ID := &"m"
const NAME := "天原"
const CENTRE := Vector3(-10, 10, 178) ## y: the rim at the middle line (the land leans along z)
const R := 132.0 ## mean radius (the outline swells and narrows around it: about 250〜300 m across)
const TILT := 4.0 ## m higher at the north rim, lower at the south
## The parts of the land: id, name, centre (local x, z from CENTRE), size.
const AREAS := [
	{"id": &"forest", "name": "空の森", "at": Vector2(-72, 8), "r": 55.0},
	{"id": &"meadow", "name": "風草の原", "at": Vector2(5, -62), "r": 62.0},
	{"id": &"hills", "name": "雲見の丘", "at": Vector2(0, 82), "r": 52.0},
	{"id": &"ruins", "name": "古の空都", "at": Vector2(66, 6), "r": 44.0},
]
const RUINS_LEVEL := 2.0 ## the old city stands on a levelled terrace this high over the lean
const HILLS := [[Vector2(0, 85), 17.0, 32.0], [Vector2(-40, 45), 8.0, 24.0], [Vector2(-80, 0), 6.0, 30.0], [Vector2(30, 110), 6.0, 20.0]]

## Monster camps: id, centre (local), monsters [[species, n, guardian?]] (at most 14 alive in all).
const CAMPS := [
	{"id": &"camp_forest", "at": Vector2(-88, 30), "mon": [[&"isletortoise", 1], [&"cloudpuff", 2]]},
	{"id": &"camp_meadow", "at": Vector2(22, -58), "mon": [[&"cloudpuff", 1], [&"galewing", 1]]},
	{"id": &"camp_hills", "at": Vector2(-18, 100), "mon": [[&"galewing", 2], [&"isletortoise", 1]]},
	{"id": &"camp_ruins", "at": Vector2(88, -22), "mon": [[&"galewing", 1, true], [&"isletortoise", 1], [&"cloudpuff", 1]]},
]
const CAMP_R := 11.0 ## how far a camp's monsters may wander
## Chests on the land: id, where (local), lifted (m above the ground; the floating stone), shown
## only once the camp falls.
const CHESTS := [
	{"id": &"m_forest", "at": Vector2(-104, -26)},
	{"id": &"m_ruins", "at": Vector2(94, -28), "camp": &"camp_ruins"},
	{"id": &"m_float", "at": Vector2(52, -14), "lift": FLOAT_LIFT, "cloud_step": true},
]
const FLOAT_LIFT := 7.0 ## the floating stone: past the double jump (about 5 m), within 雲踏み (about 8 m)
## Finds on the land: id, where (local).
const FINDS := [
	{"id": &"sky_cloudtree", "at": Vector2(-66, 12)},
	{"id": &"sky_rimfalls", "at": Vector2(-96, 76)}, # beside the north-west rim (the falls go over it)
	{"id": &"sky_star_floor", "at": Vector2(62, 14)},
]
const GATE := Vector2(84, 30) ## the sky dungeon's gate (local), at the east side of the old city
const GATE_YAW := -2.2 ## the gate's face turns toward the plaza
const SHORT_NEAR_FLOAT := 1.4 ## ruins pieces within FLOAT_CLEAR of the floating stone stay this low
const FLOAT_CLEAR := 42.0

static var _noise: FastNoiseLite

## Outline radius toward angle `a` (radians, atan2(z, x) in local space).
static func radius(a: float) -> float:
	return R * (1.0 + 0.11 * sin(2.0 * a - PI * 0.5) + 0.07 * sin(3.0 * a - 1.0) + 0.04 * sin(5.0 * a))

## Local x, z (from CENTRE) of a point given relative to the realm origin.
static func local(x: float, z: float) -> Vector2:
	return Vector2(x - CENTRE.x, z - CENTRE.z)

## Relative position of a local point (y left 0).
static func rel(l: Vector2) -> Vector3:
	return Vector3(CENTRE.x + l.x, 0.0, CENTRE.z + l.y)

## 0 at the middle, 1 on the rim, more outside.
static func frac(x: float, z: float) -> float:
	var l := local(x, z)
	if l.length() < 0.001:
		return 0.0
	return l.length() / radius(atan2(l.y, l.x))

static func contains(x: float, z: float, margin := 0.0) -> bool:
	var l := local(x, z)
	return l.length() < radius(atan2(l.y, l.x)) - margin

## The lean: the rim height along local z.
static func lean(lz: float) -> float:
	return CENTRE.y + TILT * clampf(lz / 145.0, -1.0, 1.0)

static func _bump(l: Vector2, c: Vector2, h: float, s: float) -> float:
	return h * exp(-(l - c).length_squared() / (2.0 * s * s))

static func _n(l: Vector2) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.seed = 4507
		_noise.frequency = 0.018
		_noise.fractal_octaves = 3
	return _noise.get_noise_2d(l.x, l.y)

## Ground height (relative y) at relative x, z (meant for points on the land).
static func height(x: float, z: float) -> float:
	var l := local(x, z)
	var t := frac(x, z)
	var h := 0.0
	for b in HILLS:
		h += _bump(l, b[0], b[1], b[2])
	h += _n(l) * 2.2
	var rd := l.distance_to(AREAS[3]["at"])
	h = lerpf(h, RUINS_LEVEL, 1.0 - smoothstep(30.0, 46.0, rd))
	h *= 1.0 - smoothstep(0.8, 1.0, t)
	return lean(l.y) + h

## The point on the ground at relative x, z.
static func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height(x, z), z)

## The point on the ground at a local position.
static func ground_l(l: Vector2) -> Vector3:
	var p := rel(l)
	return ground(p.x, p.z)

## A point `inset` m inside the rim toward angle `a`, on the ground.
static func rim_point(a: float, inset: float) -> Vector3:
	var l := Vector2(cos(a), sin(a)) * (radius(a) - inset)
	return ground_l(l)

## The part of the land at relative x, z (&"" off the land).
static func area_at(x: float, z: float) -> StringName:
	if not contains(x, z, -2.0):
		return &""
	var l := local(x, z)
	var best := &""
	var best_k := INF
	for a in AREAS:
		var k: float = l.distance_to(a["at"]) / a["r"]
		if k < best_k:
			best_k = k
			best = a["id"]
	return best

static func area_name(id: StringName) -> String:
	for a in AREAS:
		if a["id"] == id:
			return a["name"]
	return ""

## The camp's monsters stand on a ring around its centre (relative positions on the ground).
static func camp_spots(c: Dictionary) -> Array:
	var all := []
	for g in c["mon"]:
		for k in g[1]:
			all.append([g[0], g.size() > 2 and g[2]])
	var out := []
	var centre := ground_l(c["at"])
	for i in all.size():
		var a := TAU * i / maxf(all.size(), 1) + 0.7
		var p: Vector3 = centre + Vector3(cos(a), 0, sin(a)) * 3.5
		out.append({"sp": all[i][0], "guard": all[i][1], "at": ground(p.x, p.z), "fence": CAMP_R})
	return out

static func camp(id: StringName) -> Dictionary:
	for c in CAMPS:
		if c["id"] == id:
			return c
	return {}

static func chest(id: StringName) -> Dictionary:
	for c in CHESTS:
		if c["id"] == id:
			return c
	return {}

## Where a land chest stands (relative): on the ground, or on top of the floating stone.
static func chest_at(c: Dictionary) -> Vector3:
	return ground_l(c["at"]) + Vector3(0, c.get("lift", 0.0), 0)

## The polygon of the outline (relative x, z), for the sketch map.
static func outline(n := 72) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n:
		var a := TAU * k / n
		var p := rel(Vector2(cos(a), sin(a)) * radius(a))
		out.append(Vector2(p.x, p.z))
	return out
