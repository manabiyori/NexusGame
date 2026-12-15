class_name CityLayout
extends RefCounted
## 忘却都市 (4-6): the fixed plan of the city. Positions are relative to the realm origin (the
## middle of the plaza). The plaza and the four quarters stand over 忘却の淵 (a drop into the mist):
## the streets between them, and many bridges and stairs, are forgotten (ghosts) until a stele is
## read. This table is the source; CityRealm builds from it, tests check it.
## (Small changes from the design table: the hall of the pillar is 36 m wide and 12 m high so it
## stays inside the stone under the plaza; the upper terrace of the wind quarter is reached by
## rising winds 24 m high.)

const START := Vector3(0, 0, 21) ## where the hero stands on arrival (facing north)
const PLAZA_R := 26.0
const FALL_Y := -25.0 ## below this: 忘却の淵
const HALL_Y := -16.0 ## floor of the hall of the pillar
const HALL_HALF := 18.0
const HALL_TOP := -4.0
const HALL_ENTRY := Vector3(0, -16, 12) ## where the stairs from the plaza set the hero down
const HALL_STAIRS := Vector3(0, -16, 17.2) ## the way back up (opens once the guardian falls)
const HALL_EXIT := Vector3(9, -16, 15.5) ## the way out of the realm inside the hall
const PILLAR_R := 3.0
const NAMING := Vector3(0, -16, 4.6) ## the naming stone at the pillar's foot
const BOSS_AT := Vector3(-7, -16, -4) ## beside the pillar, in sight from the stairs
const CORE_CHEST := Vector3(0, -16, -12.5)
const ARCHIVE_DOOR := Vector3(0, -16, -17.6)
const ARCHIVE := Vector3(0, -16, -30) ## middle of 編み手の書庫 (16 × 12)
const DOOR4 := Vector3(0, 0, 0) ## the four-socket door in the plaza
const GREAT_STELE := Vector3(0, 0, 12) ## P1 on its south face, P2 on its north face
const BONFIRE := Vector3(-10, 0, 7)
const EXIT_GATE := Vector3(8, 0, 23)
const DUNGEON_GATE := Vector3(20, -2.6, 119.5) ## 忘れ路の地下, at the south end of the dry canal

## The water quarter: the basin, its water, the valve and the gate.
const BASIN := Rect2(-12, 83, 24, 24) ## x, z, width, depth (from the top)
const BASIN_FLOOR := -9.0
const WATER_TOP := -1.6
const WATER_LOW := -10.0
const DRAIN_TIME := 6.0
const CANAL := Rect2(17, 70, 6, 50) ## the dry canal (x, z, w, d), its floor 1.6 m below the quarter
const CANAL_FLOOR := -2.6
const SEALS := [&"root", &"wind", &"water", &"crystal"]
const LEVERS := [&"water", &"door"] ## the water drained (valve or lever), the four-socket door open
const TIERS := RealmData.TIER_CITY

## The parts of the city (HUD names, the sketch map, where the hero is): centre, half size (x, z).
const AREAS := [
	{"id": &"plaza", "name": "名なしの大門前", "at": Vector3(0, 0, 0), "half": Vector2(26, 26)},
	{"id": &"root", "name": "根の区", "at": Vector3(0, 2, -95), "half": Vector2(28, 28), "seal": &"root"},
	{"id": &"wind", "name": "風の区", "at": Vector3(102, 0, -19), "half": Vector2(36, 33), "seal": &"wind"},
	{"id": &"water", "name": "水の区", "at": Vector3(0, -1, 95), "half": Vector2(28, 28), "seal": &"water"},
	{"id": &"crystal", "name": "結の区", "at": Vector3(-95, 0, 0), "half": Vector2(28, 28), "seal": &"crystal"},
	{"id": &"hall", "name": "柱の間", "at": Vector3(0, -16, 0), "half": Vector2(18, 18)},
	{"id": &"archive", "name": "編み手の書庫", "at": Vector3(0, -16, -30), "half": Vector2(8, 6)},
]

## Ground pieces of the quarters (solid from the start): centre of the top, size (x, z), thickness.
const GROUND := [
	{"at": Vector3(0, 2, -95), "size": Vector2(56, 56), "t": 6.0},
	{"at": Vector3(-95, 0, 7), "size": Vector2(56, 42), "t": 6.0}, # 結の区, z -14..28
	{"at": Vector3(-96.5, 0, -21), "size": Vector2(53, 14), "t": 6.0}, # its south part, x -123..-70 (no ground east of the altar room)
]

## 風の区: the landing, five pillars and the upper terrace. "r" is the radius of a round top
## (the landing is a box, checked as a circle of r 5).
const PILLARS := [
	{"id": &"L", "at": Vector3(70, 0, 0), "r": 5.0, "box": Vector2(8, 12)},
	{"id": &"p1", "at": Vector3(84, 0, 4), "r": 6.0},
	{"id": &"p2", "at": Vector3(102, -2, 6), "r": 6.0},
	{"id": &"p3", "at": Vector3(120, -4, -6), "r": 6.0},
	{"id": &"p4", "at": Vector3(120, -2, -26), "r": 6.0},
	{"id": &"p5", "at": Vector3(104, 0, -44), "r": 6.0},
]
const TERRACE := {"at": Vector3(100, 18, -24), "size": Vector2(12, 12)} ## the altar of the wind quarter
const PILLAR_LINKS := [[&"L", &"p1"], [&"p1", &"p2"], [&"p2", &"p3"], [&"p3", &"p4"], [&"p4", &"p5"]]
## Rising winds (風穴) on the pillars: they carry the hero up to `top`, a glide from the terrace.
const WINDS := [
	{"id": &"v1", "on": &"p3", "x": 117.0, "z": -9.0, "top": 24.0},
	{"id": &"v2", "on": &"p4", "x": 117.0, "z": -25.0, "top": 24.0},
	{"id": &"v3", "on": &"p5", "x": 104.0, "z": -40.0, "top": 24.0},
]

## The twelve steles (6-5). `at` is where the hero stands to read (the stone stands just past it).
const STELES := [
	{"id": &"P1", "lv": 5, "at": Vector3(0, 0, 13.4), "yaw": 0.0, "area": &"plaza", "great": true,
		"text": "名のない門をくぐる者へ。ここでは、忘れたものは見えない。読めば思い出す。思い出せば、道が戻る。"},
	{"id": &"P2", "lv": 8, "at": Vector3(0, 0, 10.6), "yaw": PI, "area": &"plaza", "great": true, "frag": true,
		"text": ""},
	{"id": &"R1", "lv": 5, "at": Vector3(-5, 2, -71), "yaw": 0.0, "area": &"root",
		"text": "根の区。塔には、根を伝って登る道と、石を積んだ階段がある。階段は、忘れられている。"},
	{"id": &"R2", "lv": 7, "at": Vector3(17, 10, -114), "yaw": 0.0, "area": &"root",
		"text": "根は、塔のてっぺんまで届く。いちばん細い根の先に、隠した部屋への道がある。"},
	{"id": &"W1", "lv": 5, "at": Vector3(69, 0, -3.5), "yaw": -PI * 0.5, "area": &"wind",
		"text": "風の区。柱のあいだには橋がかかっていた。風を知る者は渡り、知らぬ者は橋で渡った。"},
	{"id": &"W2", "lv": 6, "at": Vector3(102, -2, 9.5), "yaw": 0.0, "area": &"wind",
		"text": "風穴は三つ。ひとつめは高く、ふたつめは遠く、みっつめは帰り道。"},
	{"id": &"S1", "lv": 5, "at": Vector3(-6, -1, 72), "yaw": PI, "area": &"water",
		"text": "水の区。水を抜く弁は底にある。息を知る者は潜り、知らぬ者は縁のレバーを引いた。"},
	{"id": &"S2", "lv": 8, "at": Vector3(-4, -9, 101), "yaw": PI, "area": &"water",
		"text": "抜けた水の底には、舟の影がある。影の下に、もうひとつの部屋がある。"},
	{"id": &"K1", "lv": 5, "at": Vector3(-71, 0, -6), "yaw": PI * 0.5, "area": &"crystal",
		"text": "結の区。光の矢は、守る者を見分けない。矢の通らぬ道は、壁の内側にある。"},
	{"id": &"K2", "lv": 6, "at": Vector3(-75, 0, 7), "yaw": PI * 0.5, "area": &"crystal",
		"text": "矢は、右、左、右の順に放たれる。光り方を覚えれば、走り抜けられる。"},
	{"id": &"C1", "lv": 5, "at": Vector3(-6, -16, 12.5), "yaw": 0.0, "area": &"hall",
		"text": "柱の間へ。四つの印をはめた者だけが、柱の下に立てる。柱は、いまも回りつづけている。"},
	{"id": &"A1", "lv": 10, "at": Vector3(0, -16, -26.5), "yaw": 0.0, "area": &"archive",
		"text": "ここは、編み手の書庫。捨てた名は、ここに置いていった。探すな。呼べ。"},
]

## Altars: the seal stand of each quarter (shows once its keeper falls).
const ALTARS := [
	{"seal": &"root", "at": Vector3(0, 16, -107), "light": Color(0.75, 1.0, 0.6)},
	{"seal": &"wind", "at": Vector3(100, 18, -27), "light": Color(0.7, 0.92, 1.0)},
	{"seal": &"water", "at": Vector3(0, -1, 119), "light": Color(0.55, 0.85, 1.0)},
	{"seal": &"crystal", "at": Vector3(-75, 0, -22), "light": Color(0.9, 0.7, 1.0)},
]
const SEAL_NAMES := {&"root": "根の息", &"wind": "風の息", &"water": "水の息", &"crystal": "結の息"}

## Monster groups: [id, centre, [[species, n, keeper?]], fence radius, altar seal or &""].
const GROUPS := [
	{"id": &"R", "at": Vector3(10, 2, -83), "mon": [[&"nameless", 2], [&"gearwarden", 1]], "fence": 12.0},
	{"id": &"R_altar", "at": Vector3(0, 16, -103), "mon": [[&"gearwarden", 1, true]], "fence": 4.5, "altar": &"root"},
	{"id": &"W_l", "at": Vector3(70, 0, 0), "mon": [[&"nameless", 1]], "fence": 3.5},
	{"id": &"W_p2", "at": Vector3(102, -2, 6), "mon": [[&"nameless", 1]], "fence": 4.5},
	{"id": &"W_p3", "at": Vector3(120, -4, -6), "mon": [[&"gearwarden", 1]], "fence": 4.5},
	{"id": &"W_p5", "at": Vector3(104, 0, -44), "mon": [[&"nameless", 1]], "fence": 4.5},
	{"id": &"W_altar", "at": Vector3(100, 18, -23), "mon": [[&"nameless", 1, true]], "fence": 4.5, "altar": &"wind"},
	{"id": &"S", "at": Vector3(-18, -1, 78), "mon": [[&"gearwarden", 2], [&"nameless", 1]], "fence": 9.0},
	{"id": &"S_altar", "at": Vector3(0, -1, 115.5), "mon": [[&"gearwarden", 1, true]], "fence": 4.0, "altar": &"water"},
	{"id": &"K", "at": Vector3(-72, 0, 1), "mon": [[&"nameless", 2]], "fence": 5.5},
	{"id": &"K_altar", "at": Vector3(-75, 0, -19), "mon": [[&"nameless", 1, true]], "fence": 3.5, "altar": &"crystal"},
]

## Chests. "ghost": shows (and opens) only once that ghost is remembered; "boss": after the guardian.
const CHESTS := [
	{"id": &"r_climb", "at": Vector3(-16, 14, -104), "area": &"root"}, # on the root pillar (根渡り)
	{"id": &"r_hidden", "at": Vector3(17, 10, -134), "area": &"root", "ghost": &"root_walk"},
	{"id": &"w_pad", "at": Vector3(122, -2, -29), "area": &"wind"}, # on p4, past the gaps (風乗り)
	{"id": &"w_bonus", "at": Vector3(133, -4, -6), "area": &"wind", "ghost": &"wind_pad"},
	{"id": &"s_valve", "at": Vector3(9, -9, 103), "area": &"water"}, # by the valve (水息)
	{"id": &"s_hidden", "at": Vector3(6, -9, 87.5), "area": &"water", "ghost": &"water_room"},
	{"id": &"k_run", "at": Vector3(-109, 0, -6), "area": &"crystal"}, # in the second corridor (晶護)
	{"id": &"k_hidden", "at": Vector3(-111, 0, -24.5), "area": &"crystal", "ghost": &"crys_room"},
	{"id": &"core", "at": CORE_CHEST, "area": &"hall", "big": true, "boss": true},
	{"id": &"a1", "at": Vector3(-5, -16, -33), "area": &"archive"},
	{"id": &"a2", "at": Vector3(5, -16, -33), "area": &"archive"},
	{"id": &"a3", "at": Vector3(0, -16, -34.2), "area": &"archive", "big": true},
]
const ARCHIVE_CHESTS := [&"a1", &"a2", &"a3"]

## The six finds.
const FINDS := [
	{"id": &"city_namebloom", "at": Vector3(-19, 0, -15)},
	{"id": &"city_playground", "at": Vector3(13, 0, -12)},
	{"id": &"city_workshop", "at": Vector3(-14, 2, -80)},
	{"id": &"city_windmill", "at": Vector3(104, 0, -46.5)},
	{"id": &"city_dry_canal", "at": Vector3(20, -2.6, 96)},
	{"id": &"city_watchpost", "at": Vector3(-71, 0, 15)},
]

## 結の区: three corridors of light arrows (x0, z0, x1, z1 of the floor inside), and their turrets
## (two each, at the two ends, shooting along the corridor; the pair takes turns).
const CORRIDORS := [
	{"id": &"c1", "rect": Rect2(-102, 10, 24, 6), "along": &"x"},
	{"id": &"c2", "rect": Rect2(-110, -16, 6, 20), "along": &"z"},
	{"id": &"c3", "rect": Rect2(-100, -24, 20, 6), "along": &"x"},
]
const TURRETS := [
	{"corridor": &"c1", "at": Vector3(-101.4, 4.0, 13), "phase": 0.0},
	{"corridor": &"c1", "at": Vector3(-78.6, 4.0, 13), "phase": 1.6},
	{"corridor": &"c2", "at": Vector3(-107, 4.0, 3.4), "phase": 0.0},
	{"corridor": &"c2", "at": Vector3(-107, 4.0, -15.4), "phase": 1.6},
	{"corridor": &"c3", "at": Vector3(-99.4, 4.0, -21), "phase": 0.0},
	{"corridor": &"c3", "at": Vector3(-80.6, 4.0, -21), "phase": 1.6},
]
const TURRET_PERIOD := 3.2
const TURRET_WARN := 0.8
const ARROW_SPEED := 18.0

# --- forgotten things --------------------------------------------------------------------------

## Forgotten things (ghosts) and the stele that brings each back. Parts: {"a", "b", "w", "t"} a
## slab whose top runs from a to b (bridges, stairs, streets) or {"box": centre, "size"} a block.
## "path": on the way a reader takes to a seal (Lv5 steles only).
static func ghosts() -> Array:
	var out := [
		{"id": &"street_n", "stele": &"P1", "path": true, "parts": [_slab(Vector3(0, 0, -25), Vector3(0, 2, -66.5), 8.0)]},
		{"id": &"street_e", "stele": &"P1", "path": true, "parts": [_slab(Vector3(25, 0, 0), Vector3(66.5, 0, 0), 8.0)]},
		{"id": &"street_s", "stele": &"P1", "path": true, "parts": [_slab(Vector3(0, 0, 25), Vector3(0, -1, 67.5), 8.0)]},
		{"id": &"street_w", "stele": &"P1", "path": true, "parts": [_slab(Vector3(-25, 0, 0), Vector3(-67.5, 0, 0), 8.0)]},
		# 根の区: stairs along the tower; a walk from the little tower to a hidden room
		{"id": &"root_stair", "stele": &"R1", "path": true, "parts": [_slab(Vector3(8, 2, -73), Vector3(8, 16, -100), 4.0)]},
		{"id": &"root_walk", "stele": &"R2", "parts": [_slab(Vector3(17, 10, -117.5), Vector3(17, 10, -129.5), 3.0),
			{"box": Vector3(17, 9.5, -133), "size": Vector3(7, 1, 7)}] + _hut_parts(Vector3(17, 10, -133), 6.0, Vector2(0, 1))},
		# 風の区: bridges over the first gaps; stairs up from p1 and a bridge to the terrace
		{"id": &"wind_bridges", "stele": &"W1", "path": true, "parts": [
			_slab(Vector3(73.5, 0, 1.2), Vector3(79, 0, 2.9), 3.0),
			_slab(Vector3(89.6, 0, 4.6), Vector3(96.4, -2, 5.6), 3.0),
			_slab(Vector3(106.6, -2, 2.9), Vector3(115.4, -4, -2.9), 3.0)]},
		{"id": &"wind_stair", "stele": &"W1", "path": true, "parts": [
			_slab(Vector3(84, 0, -1.5), Vector3(84, 18, -30.2), 4.0),
			{"box": Vector3(84, 17.5, -32.5), "size": Vector3(6, 1, 5)},
			_slab(Vector3(86.5, 18, -31), Vector3(94.6, 18, -27), 3.0)]},
		{"id": &"wind_pad", "stele": &"W2", "parts": [{"box": Vector3(133, -4.5, -6), "size": Vector3(6, 1, 6)},
			_slab(Vector3(125.6, -4, -6), Vector3(130.2, -4, -6), 2.5)]},
		# 水の区: a pier with a lever over the water; a room on the floor of the basin
		{"id": &"water_pier", "stele": &"S1", "path": true, "parts": [_slab(Vector3(6, -1, 107.5), Vector3(6, -1, 100.5), 3.0, 0.6)]},
		{"id": &"water_room", "stele": &"S2", "parts": _hut_parts(Vector3(6, -9, 87.5), 5.0, Vector2(0, 1))},
		# 結の区: a narrow way outside the inner wall to the altar room; a hidden room by the second court
		{"id": &"crys_side", "stele": &"K1", "path": true, "parts": [_slab(Vector3(-68.5, 0, -13.6), Vector3(-68.5, 0, -27.8), 3.0)]},
		{"id": &"crys_room", "stele": &"K2", "parts": _hut_parts(Vector3(-111, 0, -24.5), 5.0, Vector2(1, 0))},
	]
	return out

static func _slab(a: Vector3, b: Vector3, w: float, t := 1.0) -> Dictionary:
	return {"a": a, "b": b, "w": w, "t": t}

## A small room of three walls and a roof on a floor at `c` (the top of its floor), open toward `open`.
static func _hut_parts(c: Vector3, s: float, open: Vector2) -> Array:
	var h := 3.2
	var out := []
	for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if d == open:
			continue
		var size := Vector3(0.5, h, s) if d.y == 0.0 else Vector3(s, h, 0.5)
		out.append({"box": c + Vector3(d.x, 0, d.y) * (s * 0.5 - 0.25) + Vector3(0, h * 0.5, 0), "size": size})
	out.append({"box": c + Vector3(0, h + 0.25, 0), "size": Vector3(s + 0.6, 0.5, s + 0.6)})
	return out

static func ghost(id: StringName) -> Dictionary:
	for g in ghosts():
		if g["id"] == id:
			return g
	return {}

## Ghosts the stele `id` brings back.
static func ghosts_of(stele_id: StringName) -> Array:
	return ghosts().filter(func(g): return g["stele"] == stele_id)

# --- lookups -----------------------------------------------------------------------------------

static func stele(id: StringName) -> Dictionary:
	for s in STELES:
		if s["id"] == id:
			return s
	return {}

static func stele_ids() -> Array:
	return STELES.map(func(s): return s["id"])

static func chest_ids() -> Array:
	return CHESTS.map(func(c): return c["id"])

static func chest(id: StringName) -> Dictionary:
	for c in CHESTS:
		if c["id"] == id:
			return c
	return {}

static func find_ids() -> Array:
	return FINDS.map(func(f): return f["id"])

static func area(id: StringName) -> Dictionary:
	for a in AREAS:
		if a["id"] == id:
			return a
	return {}

static func altar(seal: StringName) -> Dictionary:
	for a in ALTARS:
		if a["seal"] == seal:
			return a
	return {}

static func pillar(id: StringName) -> Dictionary:
	for p in PILLARS:
		if p["id"] == id:
			return p
	return {}

## Strength of a part: the hall and the archive 7, the rest 6.
static func tier(area_id: StringName) -> int:
	return TIERS[&"hall"] if area_id in [&"hall", &"archive"] else TIERS[&"quarter"]

## The part of the city a point (relative) is in, or &"" (on a street, in the air).
static func area_at(p: Vector3) -> StringName:
	var under := p.y < -8.0
	for a in AREAS:
		if (a["id"] in [&"hall", &"archive"]) != under:
			continue
		var c: Vector3 = a["at"]
		var h: Vector2 = a["half"]
		if a["id"] == &"plaza":
			if Vector2(p.x, p.z).length() <= PLAZA_R:
				return a["id"]
			continue
		if absf(p.x - c.x) <= h.x and absf(p.z - c.z) <= h.y:
			return a["id"]
	return &""

## Steles a hero must read to reach every seal without the powers (the streets and the reading
## way of each quarter).
static func required_steles() -> Array:
	var out := []
	for g in ghosts():
		if g.get("path", false) and not g["stele"] in out:
			out.append(g["stele"])
	return out

## Where each monster of a group stands (relative) and how far it may wander.
static func monster_spots(g: Dictionary) -> Array:
	var all := []
	for m in g["mon"]:
		for k in m[1]:
			all.append([m[0], m.size() > 2 and m[2]])
	var out := []
	var n := all.size()
	var ring: float = minf(float(g["fence"]) * 0.45, 3.0)
	for i in n:
		var a := TAU * i / maxf(n, 1) + float(hash(g["id"]) % 100) * 0.06
		var off := Vector3(cos(a), 0, sin(a)) * (ring if n > 1 else 0.0)
		out.append({"sp": all[i][0], "guard": all[i][1], "at": g["at"] + off, "fence": g["fence"]})
	return out

## Monsters per part (for the 14-alive budget).
static func area_counts() -> Dictionary:
	var out := {}
	for g in GROUPS:
		var a := area_at(g["at"])
		for m in g["mon"]:
			out[a] = int(out.get(a, 0)) + int(m[1])
	return out

## Rule breaks of the wind quarter (empty = fine): every pillar link works both ways by the same
## jump rules as the floating land; every rising wind stands on its pillar and lands on the terrace.
static func wind_check() -> Array:
	var out := []
	for l in PILLAR_LINKS:
		for pair in [[l[0], l[1]], [l[1], l[0]]]:
			var a := pillar(pair[0])
			var b := pillar(pair[1])
			if a.is_empty() or b.is_empty():
				out.append("unknown pillar %s-%s" % pair)
				continue
			if b["at"].y - a["at"].y > SkyLayout.MAX_RISE:
				out.append("%s→%s: too high" % pair)
				continue
			var g := SkyLayout.gap(a, b)
			if g > SkyLayout.reach(a, b, false):
				out.append("%s→%s: gap %.1f > %.1f" % [pair[0], pair[1], g, SkyLayout.reach(a, b, false)])
			if g < 1.0:
				out.append("%s→%s: pillars touch" % pair)
	var t: Vector3 = TERRACE["at"]
	var half: Vector2 = TERRACE["size"] * 0.5
	for w in WINDS:
		var p := pillar(w["on"])
		if Vector2(w["x"] - p["at"].x, w["z"] - p["at"].z).length() > p["r"] - SkyLayout.WIND_RADIUS * 0.5:
			out.append("%s: not on %s" % [w["id"], w["on"]])
		var dx := maxf(absf(w["x"] - t.x) - half.x, 0.0)
		var dz := maxf(absf(w["z"] - t.z) - half.y, 0.0)
		var fall: float = w["top"] - t.y
		if fall <= 0.0 or Vector2(dx, dz).length() > SkyLayout.GLIDE_PER_DROP * fall:
			out.append("%s: lands short of the terrace" % w["id"])
		if dx <= 0.0 and dz <= 0.0:
			out.append("%s: under the terrace" % w["id"])
	return out

## Walkable pieces (relative) for falling back: {centre of the top, half size (x, z)}. Round tops
## are given as squares inside their circle.
static func pads() -> Array:
	var out := [{"at": Vector3.ZERO, "half": Vector2(PLAZA_R, PLAZA_R) * 0.7}]
	for g in GROUND:
		out.append({"at": g["at"], "half": g["size"] * 0.5})
	out.append({"at": Vector3(0, -1, 95), "half": Vector2(28, 28)})
	for p in PILLARS:
		out.append({"at": p["at"], "half": p.get("box", Vector2(p["r"], p["r"]) * 1.4) * 0.5})
	out.append({"at": TERRACE["at"], "half": TERRACE["size"] * 0.5})
	return out
