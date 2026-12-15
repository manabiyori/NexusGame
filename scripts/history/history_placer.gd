class_name HistoryPlacer
extends RefCounted
## Where the things of an opened route stand: the signposts, the bridge, the rest hut / lab.
## Static and pure: computed from the terrain and the fixed places every time (never saved).
## Nothing is put within GATE_CLEAR of a dungeon entrance that needs a power, so no signpost or
## bridge ever lets the player reach one without it.

const GATE_CLEAR := 40.0
const VILLAGE_FIRST := 75.0
const VILLAGE_CLEAR := 90.0
const SIGN_STEP := 60.0
const MAX_SIGNS := 8
const THING_CLEAR := 4.0
const SIGN_MAX_SLOPE := 35.0
const SITE_GOOD_SLOPE := 15.0
const SITE_MAX_SLOPE := 25.0
const BRIDGE_RANGES := [90.0, 140.0]
const BRIDGE_STEP := 6.0
const BRIDGE_MIN_W := 2.0
const BRIDGE_MAX_W := 14.0
const BRIDGE_MAX_DECK := 14.0
const BRIDGE_MAX_TILT := 12.0
const BRIDGE_BANK_SLOPE := 25.0
const BRIDGE_MAX_DH := 2.0

## places: {"positions": {discovery id: Vector3}, "sites": DungeonSites.plan(...)}
## Returns {route, variant, signs: [{pos, yaw, dist}], bridge: {} or {a, b, mid, yaw, length, width},
##          end: Vector3, end_radius, facility: {pos, yaw, kind}}. Empty when the target is unknown.
static func plan(route_id: StringName, gen: TerrainGen, places: Dictionary) -> Dictionary:
	var r := HistoryData.route(route_id)
	var positions: Dictionary = places.get("positions", {})
	if r.is_empty() or not positions.has(r["target"]):
		return {}
	var target: Vector3 = positions[r["target"]]
	var out := {"route": route_id, "variant": "trail", "signs": [], "bridge": {}, "end_radius": HistoryData.END_RADIUS}
	if r["variant"] == "bridge":
		var br := find_bridge(gen, target, places)
		if not br.is_empty():
			out["variant"] = "bridge"
			out["bridge"] = br
			var d: Vector3 = br["dir"]
			var perp := Vector3(-d.z, 0, d.x)
			var fac := _site(gen, br["b"] + d * 10.0, [0.0, 4.0, 8.0, 12.0, 16.0, 20.0], places, func(p): return (p - br["b"]).dot(d) > 3.0)
			if fac.is_empty(): # the far bank is too steep: the hut stands on the near bank
				fac = _site(gen, br["a"] - d * 10.0, [0.0, 4.0, 8.0, 12.0, 16.0, 20.0], places, func(p): return (p - br["a"]).dot(d) < -3.0)
			if fac.is_empty():
				fac = facility_site(gen, br["mid"], places)
			fac["yaw"] = _yaw_to(fac["pos"], br["b"])
			out["facility"] = fac
			out["end"] = _ground(gen, br["b"] + d * 6.0)
			out["end_radius"] = 6.0
			for s in [[br["a"], -d, br["b"]], [br["b"], d, fac["pos"]]]:
				for back in [1.5, 2.5, 3.5, 5.0]:
					var q: Vector3 = s[0] + s[1] * back + perp * 2.2
					if not gen.is_water(q.x, q.z) and clear_of_things(q, places):
						var p := _ground(gen, q)
						out["signs"].append({"pos": p, "yaw": _yaw_to(p, s[2]), "dist": _round10(p.distance_to(out["end"]))})
						break
			out["facility"]["kind"] = r["facility"]
			return out
	var fac := facility_site(gen, target, places)
	fac["kind"] = r["facility"]
	out["facility"] = fac
	out["end"] = fac["pos"]
	out["signs"] = sign_row(gen, fac["pos"], places)
	return out

## The rest hut / lab near `target`: 16 directions x 2 distances (10 m, 18 m) around it; the
## flattest dry spot (under 15° the one closest to 14 m toward the village).
static func facility_site(gen: TerrainGen, target: Vector3, places: Dictionary) -> Dictionary:
	var c := Village.CENTER
	var home := Vector3(c.x - target.x, 0, c.z - target.z).normalized()
	var anchor := target + home * 14.0
	var best := {}
	var best_key := INF
	for k in 16:
		var a := TAU * k / 16.0
		for r in [10.0, 18.0]:
			var p: Vector3 = target + Vector3(cos(a), 0, sin(a)) * r
			if not spot_ok(gen, p, places, VILLAGE_CLEAR):
				continue
			var slope := footprint_slope(gen, p)
			if slope >= SITE_MAX_SLOPE:
				continue
			var key := Vector2(p.x - anchor.x, p.z - anchor.z).length() if slope < SITE_GOOD_SLOPE else 1000.0 + slope
			if key < best_key:
				best_key = key
				best = {"pos": _ground(gen, p), "slope": slope}
	if best.is_empty(): # nowhere fits: the flattest dry spot further out
		for k in 16:
			var a := TAU * k / 16.0
			for r in [26.0, 34.0]:
				var p: Vector3 = target + Vector3(cos(a), 0, sin(a)) * r
				if spot_ok(gen, p, places, VILLAGE_CLEAR):
					var slope := footprint_slope(gen, p)
					if best.is_empty() or slope < best["slope"]:
						best = {"pos": _ground(gen, p), "slope": slope}
	if best.is_empty():
		best = {"pos": _ground(gen, anchor), "slope": footprint_slope(gen, anchor)}
	best["yaw"] = _yaw_to(best["pos"], target)
	return best

## Signposts from the village toward `end`: from 75 m out, every 60 m (at most 8), the last one
## just before the end. A bad spot is moved 3 m to either side, else skipped.
static func sign_row(gen: TerrainGen, end: Vector3, places: Dictionary) -> Array:
	var c := Village.CENTER
	var flat := Vector3(end.x - c.x, 0, end.z - c.z)
	var total := flat.length()
	var dir := flat / maxf(total, 0.001)
	var perp := Vector3(-dir.z, 0, dir.x)
	var out := []
	var d := VILLAGE_FIRST
	while d < total - 30.0 and out.size() < MAX_SIGNS - 1:
		var placed := false
		for along in [0.0, 15.0, -15.0]: # (4-2: also 15 m along the line, so a lake does not empty the row)
			if placed or d + along < VILLAGE_FIRST:
				continue
			for off in [0.0, 3.0, -3.0]:
				var p: Vector3 = c + dir * (d + along) + perp * off
				if spot_ok(gen, p, places, VILLAGE_FIRST) and gen.slope_deg_at(p.x, p.z) <= SIGN_MAX_SLOPE:
					var g := _ground(gen, p)
					out.append({"pos": g, "yaw": _yaw_to(g, end), "dist": _round10(Vector2(end.x - g.x, end.z - g.z).length())})
					placed = true
					break
		d += SIGN_STEP
	for back in [4.0, 7.0, 10.0]:
		var p: Vector3 = end - dir * back + perp * 2.0
		if spot_ok(gen, p, places, VILLAGE_FIRST) and gen.slope_deg_at(p.x, p.z) <= SIGN_MAX_SLOPE:
			var g := _ground(gen, p)
			out.append({"pos": g, "yaw": _yaw_to(g, end + dir * 20.0), "dist": _round10(Vector2(end.x - g.x, end.z - g.z).length())})
			break
	return out

## Dry, not on a cliff, clear of discoveries and entrances, 40 m from power-gated entrances,
## `village` m from the village centre.
static func spot_ok(gen: TerrainGen, p: Vector3, places: Dictionary, village := VILLAGE_CLEAR) -> bool:
	var c := Village.CENTER
	if Vector2(p.x - c.x, p.z - c.z).length() < village:
		return false
	if absf(p.x) > TerrainGen.HALF_SIZE - 30.0 or absf(p.z) > TerrainGen.HALF_SIZE - 30.0:
		return false
	if gen.is_water(p.x, p.z):
		return false
	return clear_of_things(p, places)

static func clear_of_things(p: Vector3, places: Dictionary) -> bool:
	for s in places.get("sites", []):
		var q: Vector3 = s["pos"]
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d < THING_CLEAR or (s.get("needs", &"") != &"" and d < GATE_CLEAR):
			return false
	var positions: Dictionary = places.get("positions", {})
	for id in positions:
		var q: Vector3 = positions[id]
		if Vector2(p.x - q.x, p.z - q.z).length() < THING_CLEAR:
			return false
	return true

## The steepest slope over a 4 m square around `p`.
static func footprint_slope(gen: TerrainGen, p: Vector3) -> float:
	var s := gen.slope_deg_at(p.x, p.z)
	for o in [Vector2(2, 2), Vector2(-2, 2), Vector2(2, -2), Vector2(-2, -2)]:
		s = maxf(s, gen.slope_deg_at(p.x + o.x, p.z + o.y))
	return s

## A short crossing near `center`: land -> water 2-14 m wide -> land, both banks gentle, at most
## 2 m apart in height, tilt 12° or less. Best = distance from centre + 4 x width. {} if none.
static func find_bridge(gen: TerrainGen, center: Vector3, places: Dictionary) -> Dictionary:
	for reach in BRIDGE_RANGES:
		var b := _scan_bridge(gen, center, reach, places)
		if not b.is_empty():
			return b
	return {}

static func _scan_bridge(gen: TerrainGen, center: Vector3, reach: float, places: Dictionary) -> Dictionary:
	var best := {}
	var best_score := INF
	var n := int(reach / BRIDGE_STEP)
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			var x := ix * BRIDGE_STEP
			var z := iz * BRIDGE_STEP
			if x * x + z * z > reach * reach:
				continue
			var p := Vector3(center.x + x, 0, center.z + z)
			if gen.is_water(p.x, p.z) or not spot_ok(gen, p, places, VILLAGE_CLEAR):
				continue
			for k in 8:
				var a := TAU * k / 8.0
				var d := Vector3(cos(a), 0, sin(a))
				var c := _crossing(gen, p, d)
				if c.is_empty():
					continue
				var mid: Vector3 = (c["a"] + c["b"]) * 0.5
				var score: float = Vector2(mid.x - center.x, mid.z - center.z).length() + 4.0 * c["width"]
				if score < best_score and spot_ok(gen, c["b"], places, VILLAGE_CLEAR) and clear_of_things(mid, places):
					best_score = score
					best = c
	if best.is_empty():
		return best
	var vc := Village.CENTER
	if Vector2(best["b"].x - vc.x, best["b"].z - vc.z).length() < Vector2(best["a"].x - vc.x, best["a"].z - vc.z).length():
		var t: Vector3 = best["a"]
		best["a"] = best["b"]
		best["b"] = t
		best["dir"] = -best["dir"]
	best["mid"] = (best["a"] + best["b"]) * 0.5
	best["yaw"] = atan2(-best["dir"].z, best["dir"].x)
	return best

## From land point `p` along `d`: water must start within 3 m, be 2-14 m wide, then land again.
static func _crossing(gen: TerrainGen, p: Vector3, d: Vector3) -> Dictionary:
	var step := 1.0
	var i := 1
	while i <= 3 and not gen.is_water(p.x + d.x * i, p.z + d.z * i):
		i += 1
	if i > 3:
		return {}
	var a := p + d * (i - 1)
	var w := 0
	while gen.is_water(p.x + d.x * (i + w), p.z + d.z * (i + w)):
		w += 1
		if w > BRIDGE_MAX_W:
			return {}
	if w < BRIDGE_MIN_W:
		return {}
	var b := p + d * (i + w)
	var length := a.distance_to(b) + 2.0 * step
	if length > BRIDGE_MAX_DECK + 0.01:
		return {}
	var ha := gen.height_at(a.x, a.z)
	var hb := gen.height_at(b.x, b.z)
	if absf(ha - hb) > BRIDGE_MAX_DH or rad_to_deg(atan2(absf(ha - hb), length)) > BRIDGE_MAX_TILT:
		return {}
	if bank_tilt(gen, a, -d) >= BRIDGE_BANK_SLOPE or bank_tilt(gen, b, d) >= BRIDGE_BANK_SLOPE:
		return {}
	a.y = ha
	b.y = hb
	return {"a": a, "b": b, "dir": d, "width": float(w), "length": length}

## How steeply the bank rises where the bridge lands: over 3 m along the way off the bridge.
## (The plain terrain slope at the water's edge also measures the drop into the river bed.)
static func bank_tilt(gen: TerrainGen, at: Vector3, away: Vector3) -> float:
	var q := at + away * 3.0
	return rad_to_deg(atan2(absf(gen.height_at(q.x, q.z) - gen.height_at(at.x, at.z)), 3.0))

static func _site(gen: TerrainGen, anchor: Vector3, radii: Array, places: Dictionary, keep: Callable) -> Dictionary:
	var best := {}
	var best_slope := INF
	for r in radii:
		for k in (1 if r == 0.0 else 12):
			var a := TAU * k / 12.0
			var p: Vector3 = anchor + Vector3(cos(a), 0, sin(a)) * r
			if not spot_ok(gen, p, places, VILLAGE_CLEAR) or not keep.call(p):
				continue
			var s := footprint_slope(gen, p)
			if s < SITE_MAX_SLOPE and s < best_slope:
				best_slope = s
				best = {"pos": _ground(gen, p), "slope": s}
		if best_slope < SITE_GOOD_SLOPE:
			break
	return best

static func _ground(gen: TerrainGen, p: Vector3) -> Vector3:
	return Vector3(p.x, gen.height_at(p.x, p.z), p.z)

## rotation.y that turns local +X toward `to`.
static func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(-(to.z - from.z), to.x - from.x)

static func _round10(d: float) -> int:
	return maxi(10, roundi(d / 10.0) * 10)

## Every point a part of the plan stands on (for checks).
static func part_points(p: Dictionary) -> Array:
	var out := []
	for s in p.get("signs", []):
		out.append(s["pos"])
	if p.has("facility"):
		out.append(p["facility"]["pos"])
	return out
