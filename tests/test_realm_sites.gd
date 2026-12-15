extends TestCase
## 11-1: where the three realm entrances stand on the map.

var _gen: TerrainGen
var _walk: Walkability
var _dungeons: Array
var _sites: Array

func _plan() -> Array:
	if _sites.is_empty():
		_gen = TerrainGen.new(GameConfig.NEXUS_SEED)
		_walk = Walkability.new(_gen)
		_dungeons = DungeonSites.plan(_gen, _walk, [])
		_sites = RealmSites.plan(_gen, _walk, [], _dungeons)
	return _sites

func _of(kind: StringName) -> Dictionary:
	for s in _plan():
		if s["kind"] == kind:
			return s
	return {}

func test_three_sites_same_every_time() -> void:
	var a := _plan()
	assert_eq(a.size(), 3)
	var b := RealmSites.plan(_gen, _walk, [], _dungeons)
	for i in a.size():
		assert_eq(a[i]["pos"], b[i]["pos"])
		assert_eq(a[i]["id"], b[i]["id"])
	assert_eq(_of(&"sky")["id"], &"realm_sky")
	assert_eq(_of(&"sky")["needs"], &"wind_ride")
	assert_eq(_of(&"deep")["needs"], &"water_breath")
	assert_eq(_of(&"city")["needs"], &"")

func test_spacing() -> void:
	var all := _plan()
	for s in all:
		var p: Vector3 = s["pos"]
		assert_true(Vector2(p.x, p.z).length() >= 130.0, "%s outside the village" % s["id"])
		var gap := 70.0 if s["kind"] == &"deep" else 110.0
		for o in all + _dungeons:
			if o != s:
				assert_true(Vector2(p.x - o["pos"].x, p.z - o["pos"].z).length() >= gap, "%s / %s" % [s["id"], o["id"]])

func test_places() -> void:
	_plan()
	var sky := _of(&"sky")
	var city := _of(&"city")
	var deep := _of(&"deep")
	assert_true(_walk.reachable(sky["pos"]))
	assert_true(_walk.reachable(city["pos"]))
	assert_true(_gen.height_at(deep["pos"].x, deep["pos"].z) < TerrainGen.WATER_LEVEL - 2.5)
	assert_true(Vector2(sky["pos"].x, sky["pos"].z).length() >= 250.0)
	assert_true(_gen.biome_at(sky["pos"].x, sky["pos"].z) in [&"highland", &"meadow"])

func test_avoid() -> void:
	_plan()
	var near := [_of(&"sky")["pos"]]
	var again := RealmSites.plan(_gen, _walk, near, _dungeons)
	for s in again:
		assert_true(Vector2(s["pos"].x - near[0].x, s["pos"].z - near[0].z).length() >= 30.0)
