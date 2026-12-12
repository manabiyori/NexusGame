extends TestCase

func test_auto_quality_picks_low_for_intel_hd() -> void:
	assert_eq(Quality.pick_auto("Intel(R) HD Graphics 620"), Quality.Level.LOW)
	assert_eq(Quality.pick_auto("Intel(R) UHD Graphics 630"), Quality.Level.LOW)
	assert_eq(Quality.pick_auto("Intel(R) Iris(R) Xe Graphics"), Quality.Level.LOW)
	assert_eq(Quality.pick_auto("NVIDIA GeForce RTX 3060"), Quality.Level.HIGH)
	assert_eq(Quality.pick_auto(""), Quality.Level.LOW)
