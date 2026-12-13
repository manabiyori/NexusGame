extends TestCase

func test_horse_is_offered_after_the_first_power() -> void:
	var s := Story.new()
	s.talked_elder = true
	assert_true(not s.horse_ready(0), "no horse before any guardian falls")
	assert_true(s.horse_ready(1))
	s.horse_given = true
	assert_true(not s.horse_ready(1), "only once")

func test_objective_sends_the_player_home_for_the_horse() -> void:
	var s := Story.new()
	s.talked_elder = true
	assert_true(s.objective(1).find("長老") >= 0, s.objective(1))
	s.horse_given = true
	assert_true(s.objective(1).find("1/4") >= 0, s.objective(1))

func test_horse_is_saved() -> void:
	var s := Story.new()
	s.horse_given = true
	var t := Story.new()
	t.from_dict(s.to_dict(), false)
	assert_true(t.horse_given)

func test_old_story_save_has_no_horse() -> void:
	var t := Story.new()
	t.from_dict({"elder": true}, false)
	assert_true(not t.horse_given)

func test_gallop_is_about_twice_a_sprint() -> void:
	assert_true(Horse.GALLOP_SPEED >= Player.SPRINT_SPEED * 1.8, "gallop %.1f" % Horse.GALLOP_SPEED)
	assert_true(Horse.WALK_SPEED > Player.WALK_SPEED)

func test_riding_blocks_melee_but_leaves_room_for_ranged() -> void:
	assert_true(not PlayerCombat.mounted_can_use(&"melee"))
	assert_true(not PlayerCombat.mounted_can_use(&"technique"))
	assert_true(PlayerCombat.mounted_can_use(&"ranged"))

func test_called_horse_stops_at_the_right_hand_side() -> void:
	var at := Horse.come_point(Vector3.ZERO, Vector3(0, 0, -1)) # facing north (-Z): right is +X
	assert_near(at.x, 2.2, 0.01)
	assert_near(at.z, 0.0, 0.01)
