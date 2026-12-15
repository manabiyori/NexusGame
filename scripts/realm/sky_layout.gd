class_name SkyLayout
extends RefCounted
## 浮遊大陸 (4-5): the fixed islands, the links between them, the rising winds and the wind rings,
## with the jump rules every link must meet. Positions are relative to the realm origin (the
## shrine island a1). This table is the source; SkyRealm builds from it, tests check it.
## (Heights differ from the first draft of the design table by 1-3 m so that every link also
## works the way back, as the design's own rule asks; s7 sits level with b4 so it is not a trap.)

## id, centre (x, y, z), radius, zone, monsters [[species, n, guardian?]], chest, find, shrine
const ISLANDS := [
	{"id": &"a1", "at": Vector3(0, 0, 0), "r": 14.0, "zone": &"A", "mon": [], "shrine": true},
	{"id": &"a2", "at": Vector3(31, 0, 0), "r": 8.0, "zone": &"A", "mon": []},
	{"id": &"a3", "at": Vector3(61, -1, 14), "r": 9.0, "zone": &"A", "mon": [[&"cloudpuff", 2]]},
	{"id": &"a4", "at": Vector3(95, -2, 34), "r": 10.0, "zone": &"A", "mon": [[&"cloudpuff", 3]]},
	{"id": &"a5", "at": Vector3(123, -3, 62), "r": 12.0, "zone": &"A", "mon": [[&"galewing", 1], [&"cloudpuff", 1]]},
	{"id": &"s1", "at": Vector3(11, -1, -29), "r": 7.0, "zone": &"A", "mon": [], "chest": true},
	{"id": &"s2", "at": Vector3(44, 0, -23), "r": 7.0, "zone": &"A", "mon": [[&"cloudpuff", 1]], "find": &"sky_moss"},
	{"id": &"s3", "at": Vector3(118, -2, 15), "r": 8.0, "zone": &"A", "mon": [[&"cloudpuff", 2]], "chest": true},
	{"id": &"s4", "at": Vector3(117, -4, 95), "r": 8.0, "zone": &"A", "mon": [[&"galewing", 1]], "find": &"sky_windbell"},
	{"id": &"b1", "at": Vector3(147, 14, 107), "r": 12.0, "zone": &"B", "mon": [], "shrine": true},
	{"id": &"b2", "at": Vector3(160, 14, 144), "r": 9.0, "zone": &"B", "mon": [[&"galewing", 2]], "chest": true},
	{"id": &"b3", "at": Vector3(157, 13, 180), "r": 10.0, "zone": &"B", "mon": [[&"isletortoise", 1], [&"cloudpuff", 2]]},
	{"id": &"b4", "at": Vector3(154, 13, 219), "r": 13.0, "zone": &"B", "mon": [[&"galewing", 2], [&"isletortoise", 1]]},
	{"id": &"s5", "at": Vector3(126, 13, 132), "r": 8.0, "zone": &"B", "mon": [[&"isletortoise", 1]], "chest": true},
	{"id": &"s6", "at": Vector3(127, 12, 180), "r": 8.0, "zone": &"B", "mon": [], "find": &"sky_inverse_falls"},
	{"id": &"s7", "at": Vector3(185, 12, 210), "r": 8.0, "zone": &"B", "mon": [[&"galewing", 1, true]], "chest": true},
	{"id": &"s10", "at": Vector3(134, 13, 154), "r": 7.0, "zone": &"B", "mon": [[&"cloudpuff", 2]], "find": &"sky_ring_dais"},
	{"id": &"c1", "at": Vector3(148, 46, 251), "r": 11.0, "zone": &"C", "mon": [], "shrine": true},
	{"id": &"c2", "at": Vector3(166, 45, 283), "r": 9.0, "zone": &"C", "mon": [[&"galewing", 2], [&"isletortoise", 1]], "chest": true},
	{"id": &"c3", "at": Vector3(194, 45, 306), "r": 10.0, "zone": &"C", "mon": [[&"isletortoise", 2], [&"galewing", 1]]},
	{"id": &"s8", "at": Vector3(152, 44, 308), "r": 8.0, "zone": &"C", "mon": [[&"cloudpuff", 2]], "find": &"sky_stepstones"},
	{"id": &"s9", "at": Vector3(208, 44, 281), "r": 7.0, "zone": &"C", "mon": [[&"isletortoise", 1]], "find": &"sky_observatory", "device": true},
	{"id": &"boss", "at": Vector3(235, 73, 321), "r": 24.0, "zone": &"C", "mon": [], "chest": true, "boss": true},
	# around 天原 (the great land, SkyLand): the step up from 雲のきざはし, and the western islets
	{"id": &"d1", "at": Vector3(42, 2.8, 22), "r": 5.0, "zone": &"A", "mon": []},
	{"id": &"w1", "at": Vector3(-160, 9, 196), "r": 8.0, "zone": &"M", "name": "綿雲の小島", "mon": [[&"cloudpuff", 2]], "chest": true},
	{"id": &"n2", "at": Vector3(-112, 12.5, 292), "r": 7.0, "zone": &"M", "name": "羽音の小島", "mon": [[&"galewing", 1]]},
	# 雲隠れの小島: only over the cloud steps (雲踏み) from w1
	{"id": &"w2", "at": Vector3(-212, 12, 158), "r": 7.0, "zone": &"M", "name": "雲隠れの島", "mon": [], "chest": true, "find": &"sky_hidden_bell", "cloud": true},
]
## Points on the rim of 天原 that the links and winds use (each stands for the rim around it; all
## of them are joined by walking over the land). y is the ground there (checked by the tests).
const PADS := [
	{"id": &"m_s", "at": Vector3(36.5, 6.1, 38.5), "r": 6.0, "zone": &"M", "mon": [], "shrine": true, "pad": true},
	{"id": &"m_e", "at": Vector3(94.3, 10.1, 179.5), "r": 6.0, "zone": &"M", "mon": [], "pad": true},
	{"id": &"m_n", "at": Vector3(101.4, 11.4, 229.5), "r": 7.0, "zone": &"M", "mon": [], "pad": true},
	{"id": &"m_w", "at": Vector3(-133.0, 10.6, 192.8), "r": 6.0, "zone": &"M", "mon": [], "pad": true},
	{"id": &"m_nw", "at": Vector3(-89.7, 12.5, 267.1), "r": 6.0, "zone": &"M", "mon": [], "pad": true},
]
## Cloud steps (雲踏み): small clouds that hold the hero only with that power, for a short while.
## from → to, and the centres of the clouds (their tops) between.
const CLOUDS := [
	{"from": &"w1", "to": &"w2", "n": 6},
]
const CLOUD_R := 2.4 ## a cloud step's radius
const CLOUD_HOLD := 2.6 ## s a cloud step holds the hero before it thins away
const CLOUD_BACK := 4.0 ## s before it is whole again
const STEP_RISE := 6.5 ## 雲踏み: a third step in the air surely reaches this high (with margin)
const STEP_TOP := 8.5 ## …and never higher than this (the most hopeful case, for "cannot reach")
const JUMP_TOP := 5.0 ## the double jump never rises higher than this
## Walkable links [from, to, wind ring on it]. Every link is checked both ways.
const LINKS := [
	[&"a1", &"a2", false], [&"a2", &"a3", false], [&"a3", &"a4", true], [&"a4", &"a5", true],
	[&"a1", &"s1", false], [&"a2", &"s2", false], [&"a4", &"s3", false], [&"a5", &"s4", false],
	[&"b1", &"b2", true], [&"b2", &"b3", false], [&"b3", &"b4", true], [&"b1", &"s5", false],
	[&"b3", &"s6", false], [&"b4", &"s7", false], [&"b2", &"s10", false], [&"s5", &"s10", false],
	[&"c1", &"c2", true], [&"c2", &"c3", true], [&"c2", &"s8", false], [&"c3", &"s9", false],
	# down only by gliding (up by the rising winds below)
	[&"b1", &"a5", false], [&"c1", &"b4", false], [&"boss", &"c3", false],
	# 天原: up from a2 by d1, across from s6 through a ring, the western islets; down from c1
	[&"a2", &"d1", false], [&"d1", &"m_s", false], [&"m_e", &"s6", true], [&"m_w", &"w1", false],
	[&"m_nw", &"n2", false], [&"c1", &"m_n", false],
]
## Rising winds: on island `from` at (x, z), up to `top`; they carry the hero to island `to`.
const WINDS := [
	{"id": &"v1", "from": &"a5", "to": &"b1", "x": 126.0, "z": 70.0, "top": 33.0},
	{"id": &"v2", "from": &"b4", "to": &"c1", "x": 152.5, "z": 229.0, "top": 53.0},
	{"id": &"v3", "from": &"c3", "to": &"boss", "x": 201.5, "z": 308.5, "top": 79.0},
	{"id": &"v4", "from": &"m_n", "to": &"c1", "x": 101.4, "z": 229.5, "top": 62.0},
]
const ZONE_NAMES := {&"A": "雲のきざはし", &"B": "風の回廊", &"C": "灯の頂", &"M": "天原"}
const BOSS_ZONE_NAME := "雲居の頂"
const WIND_RADIUS := 3.5
const WIND_LIFT := 7.5 ## m/s up inside a rising wind
const RING_BOOST := 2.5 ## s of faster gliding after a wind ring
const RING_RADIUS := 3.0
# The jump rules (5-2), from the hero's numbers with a 0.7 margin.
const DOUBLE_JUMP_GAP := 10.0
const GLIDE_GAP := 22.0
const GLIDE_PER_DROP := 2.9
const RING_GAP := 6.5 ## extra reach through a ring (2.5 s × 3.75 m/s × 0.7)
const MAX_RISE := 3.5

static func island(id: StringName) -> Dictionary:
	for i in ISLANDS:
		if i["id"] == id:
			return i
	for p in PADS:
		if p["id"] == id:
			return p
	return {}

## Islands and the rim points of 天原.
static func ids() -> Array:
	return ISLANDS.map(func(i): return i["id"]) + PADS.map(func(p): return p["id"])

static func shrines() -> Array:
	return (ISLANDS + PADS).filter(func(i): return i.get("shrine", false)).map(func(i): return i["id"])

## Chests on the islands and on 天原.
static func chests() -> Array:
	return ISLANDS.filter(func(i): return i.get("chest", false)).map(func(i): return i["id"]) + SkyLand.CHESTS.map(func(c): return c["id"])

static func finds() -> Array:
	return ISLANDS.filter(func(i): return i.has("find")).map(func(i): return i["find"]) + SkyLand.FINDS.map(func(f): return f["id"])

static func tier(id: StringName) -> int:
	if id == SkyLand.ID or not SkyLand.chest(id).is_empty():
		return RealmData.TIER_SKY[&"M"]
	return RealmData.TIER_SKY.get(island(id).get("zone", &"A"), 4)

static func zone_name(id: StringName) -> String:
	if id == &"boss":
		return BOSS_ZONE_NAME
	if id == SkyLand.ID:
		return ZONE_NAMES[&"M"]
	var isl := island(id)
	if isl.get("zone", &"") == &"M" and isl.has("name"): # an island of 天原: 天原・<its name>
		return "%s・%s" % [ZONE_NAMES[&"M"], isl["name"]]
	return ZONE_NAMES.get(island(id).get("zone", &"A"), "")

## The cloud steps of every path (relative tops), evenly between the two islands' edges.
static func cloud_steps() -> Array:
	var out := []
	for c in CLOUDS:
		var a := island(c["from"])
		var b := island(c["to"])
		var d: Vector3 = b["at"] - a["at"]
		var flat := Vector3(d.x, 0, d.z)
		var dir := flat.normalized()
		var start: Vector3 = a["at"] + dir * a["r"]
		var run: float = flat.length() - a["r"] - b["r"]
		var n: int = c["n"]
		for k in n:
			var t := float(k + 1) / (n + 1)
			var p := start + dir * run * t
			p.y = lerpf(a["at"].y, b["at"].y, float(k + 1) / (n + 1)) + 0.4
			out.append({"at": p, "path": c["to"], "k": k})
	return out

## Edge-to-edge flat gap between two islands.
static func gap(a: Dictionary, b: Dictionary) -> float:
	return Vector2(a["at"].x - b["at"].x, a["at"].z - b["at"].z).length() - a["r"] - b["r"]

## Farthest gap the hero can cross from `from` to `to` (0 when it is too high to reach).
static func reach(from: Dictionary, to: Dictionary, ring: bool) -> float:
	var drop: float = from["at"].y - to["at"].y
	if -drop > MAX_RISE:
		return 0.0
	return maxf(DOUBLE_JUMP_GAP, GLIDE_GAP + GLIDE_PER_DROP * drop + (RING_GAP if ring else 0.0))

## Rule breaks, as text (empty = every link works both ways, every wind lands).
static func check() -> Array:
	var out := []
	for l in LINKS:
		for pair in [[l[0], l[1]], [l[1], l[0]]]:
			var a := island(pair[0])
			var b := island(pair[1])
			if a.is_empty() or b.is_empty():
				out.append("unknown island %s-%s" % pair)
				continue
			if b["at"].y - a["at"].y > MAX_RISE and _wind_between(pair[0], pair[1]).is_empty():
				out.append("%s→%s: too high (%.1f m)" % [pair[0], pair[1], b["at"].y - a["at"].y])
				continue
			if b["at"].y - a["at"].y > MAX_RISE:
				continue
			var g := gap(a, b)
			if g > reach(a, b, l[2]):
				out.append("%s→%s: gap %.1f > %.1f" % [pair[0], pair[1], g, reach(a, b, l[2])])
	for w in WINDS:
		var from := island(w["from"])
		var to := island(w["to"])
		var foot: float = Vector2(w["x"] - from["at"].x, w["z"] - from["at"].z).length()
		if foot > from["r"] - WIND_RADIUS * 0.5:
			out.append("%s: not on %s" % [w["id"], w["from"]])
		var edge: float = Vector2(w["x"] - to["at"].x, w["z"] - to["at"].z).length() - to["r"]
		var fall: float = w["top"] - to["at"].y
		if fall <= 0.0 or edge > GLIDE_PER_DROP * fall:
			out.append("%s: lands short of %s (%.1f > %.1f)" % [w["id"], w["to"], edge, GLIDE_PER_DROP * fall])
	# every island can be reached from a1
	var seen := {&"a1": true}
	var grew := true
	while grew:
		grew = false
		for l in LINKS:
			for pair in [[l[0], l[1]], [l[1], l[0]]]:
				if seen.has(pair[0]) and not seen.has(pair[1]) and island(pair[1])["at"].y - island(pair[0])["at"].y <= MAX_RISE:
					seen[pair[1]] = true
					grew = true
		for w in WINDS:
			if seen.has(w["from"]) and not seen.has(w["to"]):
				seen[w["to"]] = true
				grew = true
		# the rim points of 天原 are joined by walking over the land
		if PADS.any(func(p): return seen.has(p["id"])):
			for p in PADS:
				if not seen.has(p["id"]):
					seen[p["id"]] = true
					grew = true
	for id in ids():
		if not seen.has(id) and not island(id).get("cloud", false):
			out.append("%s: cannot be reached" % id)
	return out

static func _wind_between(from: StringName, to: StringName) -> Dictionary:
	for w in WINDS:
		if w["from"] == from and w["to"] == to:
			return w
	return {}

## Wind ring centres (relative): halfway between the islands of each ring link, 2 m above the higher.
static func rings() -> Array:
	var out := []
	for l in LINKS:
		if l[2]:
			var a := island(l[0])
			var b := island(l[1])
			var mid: Vector3 = (a["at"] + b["at"]) * 0.5
			mid.y = maxf(a["at"].y, b["at"].y) + 2.0
			out.append({"at": mid, "yaw": atan2(b["at"].x - a["at"].x, b["at"].z - a["at"].z)})
	return out

## Where each monster of an island stands (relative), and how far it may wander.
static func monster_spots(isl: Dictionary) -> Array:
	var out := []
	var all := []
	for g in isl["mon"]:
		for k in g[1]:
			all.append([g[0], g.size() > 2 and g[2]])
	var n := all.size()
	var ring: float = (isl["r"] - 3.0) * 0.45
	for i in n:
		var a := TAU * i / maxf(n, 1) + float(hash(isl["id"]) % 100) * 0.06
		var off := Vector3(cos(a), 0, sin(a)) * (ring if n > 1 else 0.0)
		out.append({"sp": all[i][0], "guard": all[i][1], "at": isl["at"] + off, "fence": isl["r"] - 1.2})
	return out

## Where a warp or journey sets the hero down on island `isl` (local, on the flat top's
## plane): the middle when nobody lives there, else out near the edge on the side facing
## 天原, clear of the ring the island's monsters stand on.
const ARRIVE_EDGE := 0.8
static func arrive_at(isl: Dictionary) -> Vector3:
	if isl.get("mon", []).is_empty():
		return isl["at"]
	var to: Vector3 = SkyLand.CENTRE - isl["at"]
	var d := Vector3(to.x, 0, to.z)
	d = d.normalized() if d.length() > 0.1 else Vector3.FORWARD
	return isl["at"] + d * float(isl["r"]) * ARRIVE_EDGE

## Monsters on each zone at once (for the 14-alive budget).
static func zone_counts() -> Dictionary:
	var out := {}
	for i in ISLANDS:
		var n := 0
		for g in i["mon"]:
			n += g[1]
		out[i["zone"]] = int(out.get(i["zone"], 0)) + n
	for c in SkyLand.CAMPS:
		for g in c["mon"]:
			out[&"M"] = int(out.get(&"M", 0)) + g[1]
	return out

## Rule breaks of the cloud steps (empty = fine): each island behind clouds cannot be reached
## without them (no link, too far even with 雲踏み's third step), and each cloud is one easy jump
## from the last.
static func check_clouds() -> Array:
	var out := []
	for c in CLOUDS:
		var a := island(c["from"])
		var b := island(c["to"])
		if not b.get("cloud", false):
			out.append("%s: not marked as behind clouds" % c["to"])
		for l in LINKS:
			if c["to"] in [l[0], l[1]]:
				out.append("%s: has a plain link" % c["to"])
		for i in ISLANDS + PADS:
			if i["id"] == b["id"]:
				continue
			var best := step_reach(i, b)
			if gap(i, b) <= best:
				out.append("%s→%s: reachable without clouds (%.1f ≤ %.1f)" % [i["id"], b["id"], gap(i, b), best])
		var steps := cloud_steps().filter(func(s): return s["path"] == c["to"])
		var prev: Vector3 = a["at"]
		var prev_r: float = a["r"]
		for s in steps + [{"at": b["at"], "r": b["r"]}]:
			var p: Vector3 = s["at"]
			var r: float = s.get("r", CLOUD_R)
			var g := Vector2(p.x - prev.x, p.z - prev.z).length() - r - prev_r
			if g > DOUBLE_JUMP_GAP * 0.6 or p.y - prev.y > 1.5:
				out.append("cloud gap %.1f / rise %.1f too big" % [g, p.y - prev.y])
			prev = p
			prev_r = r
	return out

## How far 雲踏み reaches from `from` to `to` (one more step in the air, then gliding down).
static func step_reach(from: Dictionary, to: Dictionary) -> float:
	var drop: float = from["at"].y + STEP_TOP - to["at"].y
	if drop < 0.0:
		return 0.0
	return GLIDE_GAP + GLIDE_PER_DROP * drop + RING_GAP
