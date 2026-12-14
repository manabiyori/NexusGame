extends TestCase

func test_new_game_starts_with_the_elder_and_the_first_hint() -> void:
	var s := Story.new()
	assert_true(not s.intro_seen)
	assert_eq(s.tutorial_step, 0)
	assert_true(s.objective(0).find("長老") >= 0, s.objective(0))
	assert_true(s.hint() != "")

func test_tutorial_advances_and_ends() -> void:
	var s := Story.new()
	for i in Story.TUTORIAL.size():
		assert_true(s.tutorial_active())
		s.complete_step(Story.TUTORIAL[i]["id"])
	assert_true(not s.tutorial_active())
	assert_eq(s.hint(), "")

func test_completing_a_later_step_does_not_skip_ahead() -> void:
	var s := Story.new()
	s.complete_step(&"elder")
	assert_eq(s.tutorial_step, 0, "only the current step counts")

func test_hints_can_be_turned_off() -> void:
	var s := Story.new()
	s.hints_on = false
	assert_eq(s.hint(), "")

func test_objective_follows_powers_and_finale() -> void:
	var s := Story.new()
	s.talked_elder = true
	s.horse_given = true # the horse errand has its own test (test_horse.gd)
	assert_true(s.objective(0).find("0/4") >= 0, s.objective(0))
	assert_true(s.objective(3).find("3/4") >= 0)
	assert_true(s.objective(4).find("長老") >= 0, "all four: back to the elder")
	s.finale_seen = true
	assert_true(s.objective(4).find("自由") >= 0)

func test_next_guardian_is_the_first_without_its_power() -> void:
	var owned := {&"root_climb": true}
	assert_eq(Story.next_site(owned), &"big_meadow")
	assert_eq(Story.next_site({}), &"big_forest")
	assert_eq(Story.next_site({&"root_climb": true, &"wind_ride": true, &"water_breath": true, &"crystal_guard": true}), &"")

func test_round_trip_and_old_saves() -> void:
	var s := Story.new()
	s.intro_seen = true
	s.talked_elder = true
	s.complete_step(Story.TUTORIAL[0]["id"])
	var t := Story.new()
	t.from_dict(s.to_dict(), false)
	assert_true(t.intro_seen and t.talked_elder)
	assert_eq(t.tutorial_step, 1)
	var old := Story.new()
	old.from_dict({}, true)
	assert_true(not old.intro_seen, "old saves still see the story")
	assert_true(not old.tutorial_active(), "but skip the beginner hints")
