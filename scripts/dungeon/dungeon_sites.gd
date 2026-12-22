class_name DungeonSites
extends RefCounted
## Where dungeon entrances stand: one big dungeon in each area (forest, meadow, riverbank,
## highland) and several small ones. Three small ones need a boss power to reach.
## Each site: {id, big, name, biome, pos, needs, tier, seed}. Deterministic for a world.

## Big dungeons in the order they are meant to be cleared: [biome, id, name, distance band, tier]
const BIG := [
	[&"forest", &"big_forest", "根の大洞", Vector2(140, 300), 2],
	[&"meadow", &"big_meadow", "風穴の遺跡", Vector2(200, 380), 3],
	[&"riverbank", &"big_river", "沈んだ水門", Vector2(240, 440), 4],
	[&"highland", &"big_highland", "崩れた晶塔", Vector2(280, 500), 5],
]
const SMALL_NAMES := ["苔むした地下室", "古井戸の底", "狐火の洞", "崩れた見張り穴"]
## Small dungeons behind a power: [needs, name]
const GATED := [[&"root_climb", "絶壁の祠"], [&"wind_ride", "風見の塔跡"], [&"water_breath", "水底の門"]]
const SPACING := 110.0
const VILLAGE_CLEAR := 100.0
const STEP := 12.0

static func plan(gen: TerrainGen, walk: Walkability, avoid: Array) -> Array:
	var land: Array[Vector3] = []
	var deep: Array[Vector3] = []
	var x := -TerrainGen.HALF_SIZE + 40.0
	while x < TerrainGen.HALF_SIZE - 40.0:
		var z := -TerrainGen.HALF_SIZE + 40.0
		while z < TerrainGen.HALF_SIZE - 40.0:
			var h := gen.height_at(x, z)
			var p := Vector3(x, h, z)
			if Vector2(x, z).length() > VILLAGE_CLEAR and _clear_of(p, avoid, 30.0):
				if h < TerrainGen.WATER_LEVEL - 2.5:
					deep.append(p)
				elif h > TerrainGen.WATER_LEVEL + 0.4 and gen.slope_deg_at(x, z) < 22.0 and walk.reachable(p):
					land.append(p)
			z += STEP
		x += STEP
	var sites: Array = []
	var taken: Array = []
	for b in BIG:
		var band: Vector2 = b[3]
		var best := Vector3.INF
		var best_score := INF
		for p in land:
			if gen.biome_at(p.x, p.z) != b[0] or not _clear_of(p, taken, SPACING):
				continue
			var d := Vector2(p.x, p.z).length()
			var score := absf(d - (band.x + band.y) * 0.5) + (0.0 if d >= band.x and d <= band.y else 1000.0)
			if score < best_score:
				best_score = score
				best = p
		if best != Vector3.INF:
			taken.append(best)
			sites.append({"id": b[1], "big": true, "name": b[2], "biome": b[0], "pos": best,
				"needs": &"", "tier": b[4], "seed": hash(b[1])})
	var rng := RandomNumberGenerator.new()
	rng.seed = gen.seed
	var order := range(land.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = order[i]
		order[i] = order[j]
		order[j] = t
	var small_specs: Array = []
	for n in SMALL_NAMES:
		small_specs.append([&"", n])
	small_specs.append(GATED[0])
	small_specs.append(GATED[1])
	var k := 0
	for idx in order:
		if k >= small_specs.size():
			break
		var p: Vector3 = land[idx]
		if not _clear_of(p, taken, SPACING):
			continue
		taken.append(p)
		sites.append(_small(k, p, small_specs[k], gen))
		k += 1
	for p in deep:
		if _clear_of(p, taken, SPACING):
			taken.append(p)
			sites.append(_small(k, p, GATED[2], gen))
			break
	return sites

static func _small(k: int, p: Vector3, spec: Array, gen: TerrainGen) -> Dictionary:
	return {"id": StringName("small_%d" % (k + 1)), "big": false, "name": spec[1],
		"biome": gen.biome_at(p.x, p.z), "pos": p, "needs": spec[0],
		"tier": clampi(MonsterDB.tier_at(p) + (1 if spec[0] != &"" else 0), 1, 6), "seed": 1000 + k * 7919}

static func _clear_of(p: Vector3, others: Array, dist: float) -> bool:
	for o in others:
		if Vector2(p.x - o.x, p.z - o.z).length() < dist:
			return false
	return true

## 4-5: the big dungeon of 浮遊大陸, under the old city of 天原. Its gate stands inside the realm
## (RealmRun), so it is not one of the map's sites; DungeonRun builds it like the other big ones.
const SKY_ID := &"big_sky"
const SKY_NAME := "風鳴りの空殿"

static func sky_site() -> Dictionary:
	return {"id": SKY_ID, "big": true, "name": SKY_NAME, "biome": &"sky", "pos": Vector3.ZERO, "needs": &"",
		"tier": 5, "seed": 45077, "realm": &"sky", "origin": Vector3(3000.0 + 400.0 * 12.0, 0.0, 0.0)}

## 4-6: the big dungeon of 忘却都市, under the dry canal of the water quarter. Like the sky
## dungeon, its gate stands inside the realm.
const CITY_ID := &"big_city"
const CITY_NAME := "忘れ路の地下"

static func city_site() -> Dictionary:
	return {"id": CITY_ID, "big": true, "name": CITY_NAME, "biome": &"city", "pos": Vector3.ZERO, "needs": &"",
		"tier": 6, "seed": 46077, "realm": &"city", "origin": Vector3(3000.0 + 400.0 * 13.0, 0.0, 0.0)}

## 4-7: the big dungeon of 深海領域, the sunken tower in 青の回廊. Inside, the tower still holds
## its air; like the others, its gate stands inside the realm.
const DEEP_ID := &"big_deep"
const DEEP_NAME := "沈み灯の塔"

static func deep_site() -> Dictionary:
	return {"id": DEEP_ID, "big": true, "name": DEEP_NAME, "biome": &"deep", "pos": Vector3.ZERO, "needs": &"",
		"tier": 6, "seed": 47077, "realm": &"deep", "origin": Vector3(3000.0 + 400.0 * 14.0, 0.0, 0.0)}

## The big dungeon whose gate stands inside a realm (`id`), or {}.
static func realm_site(id: StringName) -> Dictionary:
	if id == SKY_ID:
		return sky_site()
	if id == CITY_ID:
		return city_site()
	if id == DEEP_ID:
		return deep_site()
	return {}
