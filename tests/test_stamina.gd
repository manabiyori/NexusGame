extends TestCase

func test_stamina_drains_and_regens() -> void:
	var s := Stamina.new()
	for i in 20:
		s.tick(0.1, true)
	assert_near(s.value, 60.0, 0.01, "after 2s sprint")
	for i in 10:
		s.tick(0.1, false)
	assert_near(s.value, 60.0, 0.01, "no regen during 1s delay")
	for i in 20:
		s.tick(0.1, false)
	assert_near(s.value, 90.0, 0.01, "after 2s regen")

func test_stamina_exhaustion_lock() -> void:
	var s := Stamina.new()
	s.tick(5.0, true)
	assert_near(s.value, 0.0, 0.01)
	assert_true(not s.can_sprint(), "locked when empty")
	s.tick(1.0, false) # regen delay
	s.tick(1.6, false) # -> 24
	assert_near(s.value, 24.0, 0.01)
	assert_true(not s.can_sprint(), "still locked at 24")
	s.tick(0.1, false) # -> 25.5
	assert_true(s.can_sprint(), "unlocked at >=25")
