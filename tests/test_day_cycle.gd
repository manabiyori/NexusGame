extends TestCase

func test_noon_and_midnight() -> void:
	var d := DayCycle.new()
	d.time_of_day = 0.5
	assert_near(d.sun_elevation_deg(), 70.0, 1.0)
	d.time_of_day = 0.0
	assert_near(d.sun_elevation_deg(), -70.0, 1.0)

func test_sunrise_at_quarter() -> void:
	var d := DayCycle.new()
	d.time_of_day = 0.25
	assert_near(d.sun_elevation_deg(), 0.0, 1.0)

func test_full_day_wraps() -> void:
	var d := DayCycle.new()
	var start := d.time_of_day
	assert_near(start, 0.3, 0.0001, "start time")
	d.advance(DayCycle.DAY_LENGTH)
	assert_near(d.time_of_day, start, 0.0001)

func test_is_night() -> void:
	var d := DayCycle.new()
	d.time_of_day = 0.0
	assert_true(d.is_night())
	d.time_of_day = 0.5
	assert_true(not d.is_night())
