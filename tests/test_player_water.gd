extends TestCase

const W := TerrainGen.WATER_LEVEL

func test_swims_over_deep_water_once_in_it() -> void:
	assert_true(Player.swim_state(W - 3.0, W - 1.3), "deep ground, body in water")

func test_wades_in_shallow_water() -> void:
	assert_true(not Player.swim_state(W - 1.0, W - 1.0), "ground reachable -> wade")

func test_falling_above_water_is_not_swimming_yet() -> void:
	assert_true(not Player.swim_state(W - 3.0, W + 2.0))

func test_float_pulls_toward_surface_level() -> void:
	var rest := Player.SWIM_FEET_Y
	assert_true(Player.swim_velocity_y(rest - 1.0) > 0.0, "rises when too deep")
	assert_true(Player.swim_velocity_y(rest + 0.5) < 0.0, "sinks when too high")
	assert_near(Player.swim_velocity_y(rest), 0.0, 0.01, "rests at float level")

func test_float_level_meets_wading_depth() -> void:
	# Floating feet sit just below the deepest wadeable ground, so swimming to a bank
	# lands the player on their feet instead of hovering or dropping.
	assert_true(Player.SWIM_FEET_Y < W - Player.MAX_WADE_DEPTH)
	assert_true(Player.SWIM_FEET_Y > W - Player.MAX_WADE_DEPTH - 0.4)

func test_swimming_drains_stamina() -> void:
	var s := Stamina.new()
	for i in 100:
		s.tick_swim(0.1, false)
	assert_near(s.value, 100.0 - Stamina.SWIM_DRAIN * 10.0, 0.01, "10 s calm swim")
	var before := s.value
	s.tick_swim(1.0, true)
	assert_near(s.value, before - Stamina.SWIM_FAST_DRAIN, 0.01, "1 s fast swim")

func test_swimming_until_empty_exhausts() -> void:
	var s := Stamina.new()
	assert_true(not s.exhausted())
	s.tick_swim(1000.0, false)
	assert_near(s.value, 0.0, 0.01)
	assert_true(s.exhausted())

func test_almost_all_land_is_climbable() -> void:
	var gen := TerrainGen.new(GameConfig.NEXUS_SEED)
	var land := 0
	var too_steep := 0
	for i in range(-480, 480, 6):
		for j in range(-480, 480, 6):
			if gen.is_water(i, j):
				continue
			land += 1
			if gen.slope_deg_at(i, j) >= Player.MAX_CLIMB_DEG:
				too_steep += 1
	assert_true(float(too_steep) / land < 0.03, "unclimbable share %.3f" % (float(too_steep) / land))

func test_exhausted_swimmer_is_sent_to_nearest_dry_land() -> void:
	var gen := TerrainGen.new(GameConfig.NEXUS_SEED)
	var lake := Vector3(-60, 0, 49) # middle of a lake near spawn
	assert_true(gen.height_at(lake.x, lake.z) < W - Player.MAX_WADE_DEPTH, "fixture is deep water")
	var dry := Player.nearest_dry(gen, lake)
	assert_true(gen.height_at(dry.x, dry.z) >= W, "lands on dry ground")
	assert_true(Vector2(dry.x - lake.x, dry.z - lake.z).length() < 40.0, "a nearby shore, not far away")
	assert_near(dry.y, gen.height_at(dry.x, dry.z), 0.01, "standing on the ground")

func test_dry_start_stays_put() -> void:
	var gen := TerrainGen.new(GameConfig.NEXUS_SEED)
	var p := Vector3(0, 0, 0)
	assert_true(Player.nearest_dry(gen, p).is_equal_approx(Vector3(0, gen.height_at(0, 0), 0)))
