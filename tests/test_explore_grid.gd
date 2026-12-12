extends TestCase

func test_ratio_starts_zero() -> void:
	var g := ExploreGrid.new()
	assert_near(g.revealed_ratio(), 0.0, 0.0001)

func test_reveal_radius() -> void:
	var g := ExploreGrid.new()
	g.reveal(Vector3.ZERO, 40.0)
	assert_true(g.is_revealed(Vector3(30, 0, 0)))
	assert_true(not g.is_revealed(Vector3(60, 0, 0)))
	assert_true(g.revealed_ratio() > 0.0)

func test_out_of_bounds_safe() -> void:
	var g := ExploreGrid.new()
	g.reveal(Vector3(9999, 0, 9999))
	assert_true(not g.is_revealed(Vector3(9999, 0, 9999)))
	assert_near(g.revealed_ratio(), 0.0, 0.0001)

func test_serialize_roundtrip() -> void:
	var g := ExploreGrid.new()
	g.reveal(Vector3(100, 0, -200))
	g.reveal(Vector3(-300, 0, 50))
	var s := g.to_base64()
	var h := ExploreGrid.new()
	h.from_base64(s)
	assert_true(h.is_revealed(Vector3(100, 0, -200)))
	assert_true(h.is_revealed(Vector3(-300, 0, 50)))
	assert_near(h.revealed_ratio(), g.revealed_ratio(), 0.00001)

func test_from_bad_base64_is_safe() -> void:
	var h := ExploreGrid.new()
	h.from_base64("not base64 ###")
	assert_near(h.revealed_ratio(), 0.0, 0.0001)

func test_changed_signal_only_on_new_cells() -> void:
	var g := ExploreGrid.new()
	var n := [0]
	g.changed.connect(func(): n[0] += 1)
	g.reveal(Vector3.ZERO)
	g.reveal(Vector3.ZERO)
	assert_eq(n[0], 1)
