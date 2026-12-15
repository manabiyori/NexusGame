extends TestCase
## 8-6: where the signposts, the bridge and the facilities stand (real terrain, fixed seed).

static var _gen: TerrainGen
static var _places := {}
static var _plans := {}

func before_each() -> void:
	if _plans.is_empty():
		_gen = TerrainGen.new(GameConfig.NEXUS_SEED)
		var walk := Walkability.new(_gen)
		var lm := Landmarks.compute(_gen, walk)
		var veg := {}
		for k in Scatter.RULES:
			veg[k] = Scatter.points(_gen, k, GameConfig.NEXUS_SEED)
		var defs: Array[DiscoveryDef] = []
		for d in HistoryData.discovery_defs().values():
			defs.append(d)
		var positions := DiscoveryPlacer.place(defs, _gen, lm, veg, walk)
		_places = {"positions": positions, "sites": DungeonSites.plan(_gen, walk, lm.values())}
		for id in HistoryData.route_ids():
			var t0 := Time.get_ticks_msec()
			_plans[id] = HistoryPlacer.plan(id, _gen, _places)
			print("  [placer] %s %s %d ms, %d signs" % [id, _plans[id].get("variant", "?"), Time.get_ticks_msec() - t0, _plans[id].get("signs", []).size()])

func test_same_every_time() -> void:
	for id in _plans:
		assert_eq(str(HistoryPlacer.plan(id, _gen, _places)), str(_plans[id]), "%s same" % id)

func test_every_route_has_a_place() -> void:
	for id in _plans:
		var p: Dictionary = _plans[id]
		assert_true(not p.is_empty(), "%s planned" % id)
		assert_true(p["signs"].size() >= 2, "%s has signposts" % id)
		var target: Vector3 = _places["positions"][HistoryData.route(id)["target"]]
		assert_true(p["end"].distance_to(target) < 160.0, "%s ends near its place" % id)

func test_away_from_gated_entrances_and_village_and_water() -> void:
	var gated: Array = _places["sites"].filter(func(s): return s["needs"] != &"")
	assert_eq(gated.size(), 3)
	var c := Village.CENTER
	for id in _plans:
		var p: Dictionary = _plans[id]
		var pts := HistoryPlacer.part_points(p)
		if not p["bridge"].is_empty():
			pts += [p["bridge"]["a"], p["bridge"]["b"], p["bridge"]["mid"]]
		for q in pts:
			for s in gated:
				assert_true(Vector2(q.x - s["pos"].x, q.z - s["pos"].z).length() >= 40.0, "%s 40 m from %s" % [id, s["name"]])
			assert_true(Vector2(q.x - c.x, q.z - c.z).length() >= 75.0, "%s outside the village" % id)
		for s in p["signs"]:
			assert_true(not _gen.is_water(s["pos"].x, s["pos"].z), "%s sign dry" % id)
		var f: Vector3 = p["facility"]["pos"]
		assert_true(not _gen.is_water(f.x, f.z), "%s facility dry" % id)
		assert_true(Vector2(f.x - c.x, f.z - c.z).length() >= 90.0)
		for q in pts:
			for d in _places["positions"]:
				var dp: Vector3 = _places["positions"][d]
				if q != p.get("bridge", {}).get("mid", Vector3.INF):
					assert_true(Vector2(q.x - dp.x, q.z - dp.z).length() >= 4.0, "%s 4 m from %s" % [id, d])
		assert_true(p["signs"].size() <= 8)

func test_facility_slope() -> void:
	for id in _plans:
		var f: Dictionary = _plans[id]["facility"]
		assert_true(HistoryPlacer.footprint_slope(_gen, f["pos"]) < 25.0, "%s slope %.1f" % [id, HistoryPlacer.footprint_slope(_gen, f["pos"])])

func test_bridge_or_trail() -> void:
	var p: Dictionary = _plans[&"aqueduct_bridge"]
	if p["variant"] == "bridge":
		var b: Dictionary = p["bridge"]
		assert_true(b["width"] >= 2.0 and b["width"] <= 14.0)
		assert_true(b["length"] <= 14.01)
		var dh := absf(b["a"].y - b["b"].y)
		assert_true(dh <= 2.0)
		assert_true(rad_to_deg(atan2(dh, b["length"])) <= 12.0)
	else:
		assert_true(p["bridge"].is_empty())
	var none := HistoryPlacer.find_bridge(_gen, Vector3(0, 0, -8), {"positions": {}, "sites": []})
	assert_true(none.is_empty(), "no river at the village: no bridge")
