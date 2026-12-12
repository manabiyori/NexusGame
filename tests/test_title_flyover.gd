extends TestCase

var gen := TerrainGen.new(GameConfig.NEXUS_SEED)
var center := Vector3(60, 0, -40)

func test_flyover_stays_well_above_ground() -> void:
	var t := 0.0
	while t < TitleFlyover.PERIOD:
		var p := TitleFlyover.pose(gen, t, center).origin
		assert_true(p.y - gen.height_at(p.x, p.z) >= 30.0, "too low at t=%.1f" % t)
		t += 0.5

func test_flyover_looks_at_center() -> void:
	for t in [0.0, 37.0, 80.0, 141.0]:
		var xf := TitleFlyover.pose(gen, t, center)
		var to := (TitleFlyover.look_target(gen, center) - xf.origin).normalized()
		assert_true((-xf.basis.z).dot(to) > 0.99)

func test_flyover_moves_smoothly() -> void:
	var t := 0.0
	while t < TitleFlyover.PERIOD:
		var a := TitleFlyover.pose(gen, t, center).origin
		var b := TitleFlyover.pose(gen, t + 0.1, center).origin
		assert_true(a.distance_to(b) < 2.0, "jump at t=%.1f" % t)
		t += 3.0

func test_title_skipped_for_dev_args() -> void:
	assert_true(TitleScreen.should_show(PackedStringArray()))
	assert_true(TitleScreen.should_show(PackedStringArray(["--quality=low", "--title-action=continue"])))
	for a in ["--skip-title", "--tour=x.log", "--camrel=1,2,3,4,5,6", "--cam=1,2,3,4,5,6", "--teleport-to=moss"]:
		assert_true(not TitleScreen.should_show(PackedStringArray([a])), a)
