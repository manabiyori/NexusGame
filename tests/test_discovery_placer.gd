extends TestCase

static var _placed := {}

func before_each() -> void:
	if _placed.is_empty():
		var gen := TerrainGen.new(GameConfig.NEXUS_SEED)
		var svc := LocalDiscoveryService.new("user://unused.json")
		var veg := {}
		for k in Scatter.RULES:
			veg[k] = Scatter.points(gen, k, GameConfig.NEXUS_SEED)
		_placed = DiscoveryPlacer.place(svc.all_defs(), gen, Landmarks.compute(gen), veg)
		svc.free()

func test_all_thirty_placed_on_land() -> void:
	assert_eq(_placed.size(), 30)
	var gen := TerrainGen.new(GameConfig.NEXUS_SEED)
	for id in _placed:
		var p: Vector3 = _placed[id]
		assert_true(not gen.is_water(p.x, p.z), "%s in water" % id)
		assert_true(absf(p.x) < 480.0 and absf(p.z) < 480.0, "%s at map edge" % id)

func test_spread_next_find_within_reach() -> void:
	var pts: Array = _placed.values()
	for i in pts.size():
		var best := INF
		for j in pts.size():
			if i != j:
				best = minf(best, Vector2(pts[i].x - pts[j].x, pts[i].z - pts[j].z).length())
		assert_true(best <= 160.0, "isolated find, nearest %f" % best)

func test_something_near_spawn() -> void:
	var near := 0
	for p in _placed.values():
		if Vector2(p.x, p.z).length() < 60.0:
			near += 1
	assert_true(near >= 1, "no discovery near spawn")

## Independent check: flood fill from spawn (Walkability) must reach every discovery.
func test_all_discoveries_reachable_on_foot() -> void:
	var w := Walkability.new(TerrainGen.new(GameConfig.NEXUS_SEED))
	for id in _placed:
		assert_true(w.reachable(_placed[id]), "%s at %s is not reachable on foot" % [id, _placed[id]])
