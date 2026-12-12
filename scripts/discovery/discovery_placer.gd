class_name DiscoveryPlacer
extends RefCounted
## Decides where each discovery lives. Deterministic. Keeps finds spread out but never isolated:
## each new spot is within REACH of an existing spot (or spawn), as far as possible from all others.

const REACH := 140.0
const LIMIT := 440.0
const NEAR_SPAWN := Vector2(25.0, 55.0)

static func place(defs: Array[DiscoveryDef], gen: TerrainGen, landmarks: Dictionary, veg: Dictionary, walk: Walkability = null) -> Dictionary:
	if walk == null:
		walk = Walkability.new(gen)
	var out := {}
	var anchors: Array[Vector3] = [TerrainGen.SPAWN_POS]
	var rest: Array[DiscoveryDef] = []
	for d in defs:
		if landmarks.has(d.placement):
			out[d.id] = landmarks[d.placement]
			anchors.append(landmarks[d.placement])
		else:
			rest.append(d)
	var pools := {}
	for d in rest:
		if not pools.has(d.placement):
			pools[d.placement] = _pool(d.placement, gen, veg, walk)
	# One early find close to spawn.
	if not rest.is_empty():
		var first: DiscoveryDef = rest.pop_front()
		var best := Vector3.ZERO
		var best_err := INF
		for p in pools[first.placement]:
			var r := Vector2(p.x, p.z).length()
			var err := absf(r - (NEAR_SPAWN.x + NEAR_SPAWN.y) * 0.5)
			if r >= NEAR_SPAWN.x and r <= NEAR_SPAWN.y and err < best_err:
				best_err = err
				best = p
		if best_err == INF:
			best = _farthest(pools[first.placement], anchors)
		out[first.id] = best
		anchors.append(best)
	for d in rest:
		var p := _farthest(pools[d.placement], anchors)
		out[d.id] = p
		anchors.append(p)
	return out

## Candidate within REACH of some anchor that maximizes the distance to the nearest anchor.
static func _farthest(pool: PackedVector3Array, anchors: Array[Vector3]) -> Vector3:
	var best := pool[0] if not pool.is_empty() else Vector3.ZERO
	var best_score := -INF
	for p in pool:
		var nearest := INF
		for a in anchors:
			nearest = minf(nearest, Vector2(p.x - a.x, p.z - a.z).length())
		if nearest <= REACH and nearest > best_score:
			best_score = nearest
			best = p
	return best

static func _pool(kind: StringName, gen: TerrainGen, veg: Dictionary, walk: Walkability) -> PackedVector3Array:
	var src := PackedVector3Array()
	if kind == &"riverbank":
		var x := -LIMIT
		while x <= LIMIT:
			var z := -LIMIT
			while z <= LIMIT:
				if not gen.is_water(x, z) and gen.slope_deg_at(x, z) < 30.0 and walk.reachable(Vector3(x, 0, z)):
					for a in 8:
						var d := Vector2(cos(a * TAU / 8.0), sin(a * TAU / 8.0)) * 7.0
						if gen.is_water(x + d.x, z + d.y):
							src.append(Vector3(x, gen.height_at(x, z), z))
							break
				z += 8.0
			x += 8.0
		return src
	var pts: PackedVector3Array = veg.get(kind, PackedVector3Array())
	var stride := maxi(1, pts.size() / 600)
	for i in range(0, pts.size(), stride):
		var p := pts[i]
		if absf(p.x) < LIMIT and absf(p.z) < LIMIT and not gen.is_water(p.x, p.z) and walk.reachable(p):
			src.append(p)
	return src
