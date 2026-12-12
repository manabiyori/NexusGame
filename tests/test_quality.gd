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

## Title screen ("showcase"): full vegetation range so the forest reads from the air;
## resolution stays at 60% (full resolution measured 10fps on HD 620).
func test_showcase_draws_full_vegetation_range() -> void:
	var vp := SubViewport.new()
	var env := Environment.new()
	Quality.showcase = true
	Quality.apply(Quality.Level.LOW, vp, env)
	assert_true(absf(vp.scaling_3d_scale - 0.6) < 0.001)
	assert_eq(Quality.vegetation_range_mult(&"tree"), 1.0)
	Quality.showcase = false
	Quality.apply(Quality.Level.LOW, vp, env)
	assert_true(absf(vp.scaling_3d_scale - 0.6) < 0.001)
	assert_true(Quality.vegetation_range_mult(&"tree") < 1.0)
	vp.free()
