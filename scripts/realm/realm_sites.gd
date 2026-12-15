class_name RealmSites
extends RefCounted
## Where the three realm entrances stand on the map (from the world seed only; never saved):
## 風の環 on the highest highland ground, 水底の渦 at the deepest river bottom, 名のない門 at the
## walkable ground farthest from the village. Same dictionaries as DungeonSites, plus "realm"/"kind".

const VILLAGE_CLEAR := 130.0
const SPACING := 110.0
const DEEP_SPACING := 70.0 ## the deep entrance may come this close when nothing farther is found
const AVOID := 30.0
const MAX_SLOPE := 18.0
const SKY_MIN := 250.0 ## 風の環 at least this far from the village
const STEP := 12.0

static func plan(gen: TerrainGen, walk: Walkability, avoid: Array, dungeon_sites: Array) -> Array:
	var land: Array[Vector3] = []
	var deep: Array[Vector3] = []
	var x := -TerrainGen.HALF_SIZE + 40.0
	while x < TerrainGen.HALF_SIZE - 40.0:
		var z := -TerrainGen.HALF_SIZE + 40.0
		while z < TerrainGen.HALF_SIZE - 40.0:
			var h := gen.height_at(x, z)
			var p := Vector3(x, h, z)
			if Vector2(x, z).length() >= VILLAGE_CLEAR and _clear_of(p, avoid, AVOID):
				if h < TerrainGen.WATER_LEVEL - 2.5:
					deep.append(p)
				elif h > TerrainGen.WATER_LEVEL + 0.4 and gen.slope_deg_at(x, z) < MAX_SLOPE and walk.reachable(p):
					land.append(p)
			z += STEP
		x += STEP
	var taken: Array = dungeon_sites.map(func(s): return s["pos"])
	var out: Array = []
	# 風の環: the highest highland spot (else meadow), 250 m or more from the village
	var sky := Vector3.INF
	for biome in [&"highland", &"meadow"]:
		for p in land:
			if gen.biome_at(p.x, p.z) == biome and Vector2(p.x, p.z).length() >= SKY_MIN and _clear_of(p, taken, SPACING) \
					and (sky == Vector3.INF or p.y > sky.y):
				sky = p
		if sky != Vector3.INF:
			break
	if sky != Vector3.INF:
		taken.append(sky)
		out.append(_site(&"sky", sky, gen))
	# 名のない門: the walkable ground farthest from the village
	var city := Vector3.INF
	for p in land:
		if _clear_of(p, taken, SPACING) and (city == Vector3.INF or Vector2(p.x, p.z).length() > Vector2(city.x, city.z).length()):
			city = p
	# 水底の渦: the lowest deep water, clear of the water gate (110 m, else 70 m)
	var gate: Array = dungeon_sites.filter(func(s): return s.get("needs", &"") == &"water_breath").map(func(s): return s["pos"])
	var others: Array = taken.duplicate()
	if city != Vector3.INF:
		others.append(city)
	var dp := Vector3.INF
	for gap in [SPACING, DEEP_SPACING]:
		for p in deep:
			if _clear_of(p, others, gap) and _clear_of(p, gate, gap) and (dp == Vector3.INF or p.y < dp.y):
				dp = p
		if dp != Vector3.INF:
			break
	if dp != Vector3.INF:
		out.append(_site(&"deep", dp, gen))
	if city != Vector3.INF:
		out.append(_site(&"city", city, gen))
	return out

static func _site(kind: StringName, p: Vector3, gen: TerrainGen) -> Dictionary:
	return {"id": RealmData.SITE_IDS[kind], "big": true, "realm": true, "kind": kind, "name": RealmData.NAMES[kind],
		"gate": RealmData.GATE_NAMES[kind], "biome": kind, "pos": p, "needs": RealmData.NEEDS[kind],
		"tier": RealmData.TIER_SKY[&"A"] if kind == &"sky" else 6, "seed": hash(RealmData.SITE_IDS[kind])}

static func _clear_of(p: Vector3, others: Array, dist: float) -> bool:
	for o in others:
		if Vector2(p.x - o.x, p.z - o.z).length() < dist:
			return false
	return true
