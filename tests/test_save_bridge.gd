extends TestCase

func test_capture_restore_roundtrip() -> void:
	var grid := ExploreGrid.new()
	grid.reveal(Vector3(120, 0, -80))
	var day := DayCycle.new()
	day.time_of_day = 0.77
	var data := SaveBridge.capture(Vector3(12.5, 30.0, -7.25), grid, day)
	# must survive JSON
	data = JSON.parse_string(JSON.stringify(data))
	var grid2 := ExploreGrid.new()
	var day2 := DayCycle.new()
	var out := SaveBridge.restore(data, grid2, day2)
	assert_eq(out["player_pos"], Vector3(12.5, 30.0, -7.25))
	assert_true(grid2.is_revealed(Vector3(120, 0, -80)))
	assert_near(day2.time_of_day, 0.77, 0.0001)

func test_restore_missing_keys_uses_defaults() -> void:
	var grid := ExploreGrid.new()
	var day := DayCycle.new()
	var out := SaveBridge.restore({}, grid, day)
	assert_eq(out["player_pos"], TerrainGen.SPAWN_POS)
	assert_near(grid.revealed_ratio(), 0.0, 0.0001)
	assert_near(day.time_of_day, 0.3, 0.0001)

func test_restore_garbage_values_uses_defaults() -> void:
	var grid := ExploreGrid.new()
	var day := DayCycle.new()
	var out := SaveBridge.restore({"player_pos": "x", "time_of_day": "noon", "map": 5}, grid, day)
	assert_eq(out["player_pos"], TerrainGen.SPAWN_POS)
	assert_near(day.time_of_day, 0.3, 0.0001)
