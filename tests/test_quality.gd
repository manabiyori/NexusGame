extends TestCase

func test_auto_quality_picks_low_for_intel_hd() -> void:
	assert_eq(Quality.pick_auto("Intel(R) HD Graphics 620"), Quality.Level.LOW)
	assert_eq(Quality.pick_auto("Intel(R) UHD Graphics 630"), Quality.Level.LOW)
	assert_eq(Quality.pick_auto("Intel(R) Iris(R) Xe Graphics"), Quality.Level.LOW)
	assert_eq(Quality.pick_auto("NVIDIA GeForce RTX 3060"), Quality.Level.HIGH)
	assert_eq(Quality.pick_auto(""), Quality.Level.LOW)

## FSR's automatic negative texture LOD bias turned LOW into "TV static" grain
## (no temporal AA to resolve it); LOW must upscale plainly.
func test_low_upscales_without_fsr_grain() -> void:
	var vp := SubViewport.new()
	var env := Environment.new()
	Quality.apply(Quality.Level.LOW, vp, env)
	assert_eq(vp.scaling_3d_mode, Viewport.SCALING_3D_MODE_BILINEAR)
	assert_true(absf(vp.scaling_3d_scale - 0.6) < 0.001)
	vp.free()
