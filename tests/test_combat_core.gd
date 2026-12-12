extends TestCase

func test_damage_subtracts_half_defense_and_never_below_one() -> void:
	assert_eq(CombatMath.damage(10, 4, 1.0), 8)
	assert_eq(CombatMath.damage(3, 40, 1.0), 1)
	assert_eq(CombatMath.damage(10, 0, 1.1), 11)

func test_new_stats_start_at_level_one_full_health() -> void:
	var s := PlayerStats.new()
	assert_eq(s.level, 1)
	assert_eq(s.hp, s.max_hp())
	assert_eq(s.max_hp(), 60)

func test_taking_damage_and_dying() -> void:
	var s := PlayerStats.new()
	s.take(25)
	assert_eq(s.hp, 35)
	assert_true(not s.is_dead())
	s.take(100)
	assert_eq(s.hp, 0)
	assert_true(s.is_dead())

func test_heal_is_capped() -> void:
	var s := PlayerStats.new()
	s.take(30)
	s.heal(500)
	assert_eq(s.hp, s.max_hp())

func test_exp_levels_up_and_raises_stats() -> void:
	var s := PlayerStats.new()
	var need := PlayerStats.exp_to_next(1)
	assert_eq(need, 20)
	var gained := s.gain_exp(need + 5)
	assert_eq(gained, 1)
	assert_eq(s.level, 2)
	assert_eq(s.xp, 5)
	assert_eq(s.max_hp(), 72)
	assert_eq(s.hp, s.max_hp(), "level up refills health")
	assert_eq(s.base_attack(), 6)

func test_big_exp_gives_several_levels() -> void:
	var s := PlayerStats.new()
	assert_true(s.gain_exp(1000) >= 3)

func test_stats_round_trip() -> void:
	var s := PlayerStats.new()
	s.gain_exp(30)
	s.take(10)
	var t := PlayerStats.new()
	t.from_dict(s.to_dict())
	assert_eq(t.level, s.level)
	assert_eq(t.xp, s.xp)
	assert_eq(t.hp, s.hp)

func test_stats_from_bad_data_keeps_defaults() -> void:
	var t := PlayerStats.new()
	t.from_dict({"level": "x", "hp": -5})
	assert_eq(t.level, 1)
	assert_eq(t.hp, t.max_hp())
