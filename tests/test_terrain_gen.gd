extends TestCase

const SEED := 20261212

func _grid(step: float) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var x := -TerrainGen.HALF_SIZE
	while x < TerrainGen.HALF_SIZE:
		var z := -TerrainGen.HALF_SIZE
		while z < TerrainGen.HALF_SIZE:
			pts.append(Vector2(x, z))
			z += step
		x += step
	return pts

func test_deterministic() -> void:
	var a := TerrainGen.new(SEED)
	var b := TerrainGen.new(SEED)
	var c := TerrainGen.new(SEED + 1)
	var differs := false
	for i in 10:
		var x := -400.0 + i * 83.0
		var z := 300.0 - i * 61.0
		assert_eq(a.height_at(x, z), b.height_at(x, z))
		if not is_equal_approx(a.height_at(x, z), c.height_at(x, z)):
			differs = true
	assert_true(differs, "different seed should change terrain")

func test_height_range() -> void:
	var g := TerrainGen.new(SEED)
	for p in _grid(32.0):
		var h := g.height_at(p.x, p.y)
		assert_true(h >= 0.0 and h <= TerrainGen.MAX_HEIGHT, "h=%f at %s" % [h, p])

func test_spawn_is_walkable() -> void:
	var g := TerrainGen.new(SEED)
	for i in 16:
		var ang := TAU * i / 16.0
		for r in [0.0, 10.0, 20.0]:
			var x: float = TerrainGen.SPAWN_POS.x + cos(ang) * r
			var z: float = TerrainGen.SPAWN_POS.z + sin(ang) * r
			assert_true(g.slope_deg_at(x, z) < 25.0, "slope %f" % g.slope_deg_at(x, z))
			assert_true(not g.is_water(x, z), "water at spawn")

func test_has_variety() -> void:
	var g := TerrainGen.new(SEED)
	var biomes := {}
	var water := 0
	var pts := _grid(16.0)
	for p in pts:
		biomes[g.biome_at(p.x, p.y)] = true
		if g.is_water(p.x, p.y):
			water += 1
	for b in [&"meadow", &"forest", &"riverbank", &"highland"]:
		assert_true(biomes.has(b), "missing biome %s" % b)
	var ratio := float(water) / pts.size()
	assert_true(ratio >= 0.02 and ratio <= 0.15, "water ratio %f" % ratio)
