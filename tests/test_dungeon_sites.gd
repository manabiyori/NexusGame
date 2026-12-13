extends TestCase

var _sites: Array
var _gen: TerrainGen

func _plan() -> Array:
	if _sites.is_empty():
		_gen = TerrainGen.new(GameConfig.NEXUS_SEED)
		_sites = DungeonSites.plan(_gen, Walkability.new(_gen), [])
	return _sites

func test_four_big_one_per_area() -> void:
	var bigs := _plan().filter(func(s): return s["big"])
	assert_eq(bigs.size(), 4)
	var biomes := {}
	for s in bigs:
		assert_eq(_gen.biome_at(s["pos"].x, s["pos"].z), s["biome"], "%s stands in its own area" % s["id"])
		biomes[s["biome"]] = true
	assert_eq(biomes.size(), 4)

func test_small_sites_and_gates() -> void:
	var smalls := _plan().filter(func(s): return not s["big"])
	assert_true(smalls.size() >= 6 and smalls.size() <= 8)
	var needs := {}
	for s in smalls:
		if s["needs"] != &"":
			needs[s["needs"]] = true
		var wet: bool = _gen.height_at(s["pos"].x, s["pos"].z) < TerrainGen.WATER_LEVEL
		assert_eq(wet, s["needs"] == &"water_breath", "only the diving site is under water")
	assert_true(needs.size() >= 2 and needs.size() <= 3)

func test_spacing_and_village() -> void:
	var all := _plan()
	for a in all:
		var p: Vector3 = a["pos"]
		assert_true(Vector2(p.x, p.z).length() > 90.0, "%s outside the village" % a["id"])
		for b in all:
			if a != b:
				assert_true(p.distance_to(b["pos"]) > 90.0, "%s far from %s" % [a["id"], b["id"]])

func test_deterministic_and_unique_ids() -> void:
	var a := _plan()
	var b := DungeonSites.plan(_gen, Walkability.new(_gen), [])
	assert_eq(str(a), str(b))
	var ids := {}
	for s in a:
		ids[s["id"]] = true
	assert_eq(ids.size(), a.size())
