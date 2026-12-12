extends TestCase

const W := TerrainGen.WATER_LEVEL

func test_land_to_deep_water_blocked() -> void:
	assert_true(Player.blocks_move(W + 2.0, W - 3.0))

func test_land_to_land_allowed() -> void:
	assert_true(not Player.blocks_move(W + 2.0, W + 5.0))

func test_wading_depth_allowed() -> void:
	assert_true(not Player.blocks_move(W + 1.0, W - 1.0))

func test_stuck_in_deep_water_can_move_toward_shallower() -> void:
	assert_true(not Player.blocks_move(W - 4.0, W - 3.0), "escape toward shallower")
	assert_true(Player.blocks_move(W - 4.0, W - 5.0), "not deeper")
