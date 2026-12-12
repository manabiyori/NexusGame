extends TestCase

var gen := TerrainGen.new(GameConfig.NEXUS_SEED)

func test_camps_are_deterministic() -> void:
	var a := MonsterSpawner.camps(gen)
	var b := MonsterSpawner.camps(gen)
	assert_eq(a.size(), b.size())
	assert_true(a[0]["pos"].is_equal_approx(b[0]["pos"]))

func test_a_good_number_of_camps() -> void:
	var n := MonsterSpawner.camps(gen).size()
	assert_true(n >= 40 and n <= 220, "camps %d" % n)

func test_no_camps_in_the_village_water_or_cliffs() -> void:
	for c in MonsterSpawner.camps(gen):
		var p: Vector3 = c["pos"]
		assert_true(Vector2(p.x, p.z).length() > MonsterSpawner.VILLAGE_SAFE, "outside village")
		assert_true(not gen.is_water(p.x, p.z), "not in water")
		assert_true(gen.slope_deg_at(p.x, p.z) < 30.0, "not on a cliff")
		assert_near(p.y, gen.height_at(p.x, p.z), 0.01)

func test_camp_species_are_known_and_counts_small() -> void:
	for c in MonsterSpawner.camps(gen):
		assert_true(c["species"] in MonsterDB.ids())
		assert_true(c["count"] >= 1 and c["count"] <= 3)

func test_safe_zone_blocks_a_camp() -> void:
	var c: Dictionary = MonsterSpawner.camps(gen)[0]
	assert_true(MonsterSpawner.in_safe_zone(c["pos"], [[c["pos"] + Vector3(5, 0, 0), 20.0]]))
	assert_true(not MonsterSpawner.in_safe_zone(c["pos"], [[c["pos"] + Vector3(50, 0, 0), 20.0]]))

func test_gentle_monsters_near_the_village() -> void:
	var near := 0
	for c in MonsterSpawner.camps(gen):
		if Vector2(c["pos"].x, c["pos"].z).length() < MonsterSpawner.GENTLE_RADIUS:
			near += 1
			assert_true(c["species"] != &"thornback", "no thornback near the village")
	assert_true(near >= 3, "some monsters to practice on nearby (%d)" % near)
