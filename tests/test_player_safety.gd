extends TestCase

func test_boundary_clamp() -> void:
	var p := PlayerSafety.new()
	assert_eq(p.clamp_to_bounds(Vector3(600, 10, -700), 512.0), Vector3(510, 10, -510))
	assert_eq(p.clamp_to_bounds(Vector3(5, 10, 5), 512.0), Vector3(5, 10, 5))

func test_respawn_below_kill_height() -> void:
	var p := PlayerSafety.new()
	assert_true(p.should_respawn(Vector3(0, -51, 0)))
	assert_true(not p.should_respawn(Vector3(0, -49, 0)))

func test_record_safe_only_on_floor() -> void:
	var p := PlayerSafety.new()
	p.record_safe(Vector3(1, 2, 3), true)
	p.record_safe(Vector3(9, 9, 9), false)
	assert_eq(p.last_safe, Vector3(1, 2, 3))
