extends TestCase

static var _gen: TerrainGen

func before_each() -> void:
	if _gen == null:
		_gen = TerrainGen.new(GameConfig.NEXUS_SEED)

func test_scatter_deterministic() -> void:
	var a := Scatter.points(_gen, &"tree", 7)
	var b := Scatter.points(_gen, &"tree", 7)
	assert_true(a.size() > 100, "some trees: %d" % a.size())
	assert_eq(a, b)

func test_no_trees_in_water_or_steep() -> void:
	for p in Scatter.points(_gen, &"tree", 7):
		assert_true(not _gen.is_water(p.x, p.z), "tree in water %s" % p)
		assert_true(_gen.slope_deg_at(p.x, p.z) < 30.0, "tree on steep %s" % p)
		assert_near(p.y, _gen.height_at(p.x, p.z), 0.01, "y on ground")

func test_forest_denser_than_meadow() -> void:
	var trees := {&"forest": 0, &"meadow": 0}
	for p in Scatter.points(_gen, &"tree", 7):
		var b := _gen.biome_at(p.x, p.z)
		if trees.has(b):
			trees[b] += 1
	var area := {&"forest": 0, &"meadow": 0}
	var x := -500.0
	while x < 500.0:
		var z := -500.0
		while z < 500.0:
			var b := _gen.biome_at(x, z)
			if area.has(b):
				area[b] += 1
			z += 10.0
		x += 10.0
	var df := float(trees[&"forest"]) / maxf(area[&"forest"], 1)
	var dm := float(trees[&"meadow"]) / maxf(area[&"meadow"], 1)
	assert_true(df > dm * 3.0, "forest %f vs meadow %f" % [df, dm])

func test_glowplants_only_forest_or_riverbank() -> void:
	var pts := Scatter.points(_gen, &"glowplant", 7)
	assert_true(pts.size() > 10, "some glowplants")
	for p in pts:
		assert_true(_gen.biome_at(p.x, p.z) in [&"forest", &"riverbank"], "glowplant biome")

func test_landmarks_spread() -> void:
	var pos := Landmarks.compute(_gen)
	var keys := [&"giant_tree", &"waterfall", &"ruins", &"lookout"]
	for k in keys:
		assert_true(pos.has(k), "missing %s" % k)
	for i in keys.size():
		var a: Vector3 = pos[keys[i]]
		assert_true(Vector2(a.x, a.z).length() >= 150.0, "%s too close to spawn" % keys[i])
		for j in range(i + 1, keys.size()):
			var b: Vector3 = pos[keys[j]]
			assert_true(Vector2(a.x - b.x, a.z - b.z).length() >= 200.0, "%s-%s too close" % [keys[i], keys[j]])

func test_spawn_clear_of_trees_and_rocks() -> void:
	for kind in [&"tree", &"rock"]:
		for p in Scatter.points(_gen, kind, 7):
			assert_true(Vector2(p.x, p.z).distance_to(Vector2(TerrainGen.SPAWN_POS.x, TerrainGen.SPAWN_POS.z)) >= Scatter.SPAWN_CLEAR, "%s at spawn %s" % [kind, p])
