extends TestCase

func test_bearing_ahead_and_right() -> void:
	assert_near(Compass.bearing_offset(0.0, Vector3.ZERO, Vector3(0, 0, -50)), 0.0, 1.0)
	assert_near(Compass.bearing_offset(0.0, Vector3.ZERO, Vector3(50, 0, 0)), 90.0, 1.0)
	assert_near(Compass.bearing_offset(0.0, Vector3.ZERO, Vector3(-50, 0, 0)), -90.0, 1.0)

func test_bearing_follows_camera_turn() -> void:
	# camera turned to face east (yaw -90deg): an east target is straight ahead
	assert_near(Compass.bearing_offset(deg_to_rad(-90.0), Vector3.ZERO, Vector3(50, 0, 0)), 0.0, 1.0)

func test_bearing_wraps() -> void:
	for yaw in [-7.0, -3.0, 0.0, 2.5, 9.0]:
		for t in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-3, 0, -1)]:
			var b := Compass.bearing_offset(yaw, Vector3.ZERO, t)
			assert_true(b >= -180.0 and b <= 180.0, "bearing %f" % b)

func test_hint_strength() -> void:
	assert_near(Compass.hint_strength(50.0), 1.0, 0.001)
	assert_near(Compass.hint_strength(130.0), 0.5, 0.01)
	assert_near(Compass.hint_strength(250.0), 0.0, 0.001)
