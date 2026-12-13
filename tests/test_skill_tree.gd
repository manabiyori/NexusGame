extends TestCase

func test_points_come_from_levels() -> void:
	var t := SkillTree.new()
	assert_eq(t.points_available(1), 0)
	assert_eq(t.points_available(5), 4)

func test_learn_needs_points_and_prerequisites() -> void:
	var t := SkillTree.new()
	assert_true(not t.learn(&"sw_edge", 1), "no points at level 1")
	assert_true(not t.learn(&"sw_spin", 10), "needs sw_edge first")
	assert_true(t.learn(&"sw_edge", 10))
	assert_true(t.learn(&"sw_spin", 10))
	assert_eq(t.rank(&"sw_spin"), 1)
	assert_true(not t.learn(&"sw_spin", 10), "an active skill has one rank")
	assert_eq(t.points_available(10), 7)

func test_bonus_sums_ranks() -> void:
	var t := SkillTree.new()
	for i in 3:
		t.learn(&"sw_edge", 20)
	assert_near(t.bonus(&"attack_pct"), 0.12, 0.0001)
	assert_eq(t.bonus(&"nonexistent"), 0.0)

func test_respec_refunds_everything() -> void:
	var t := SkillTree.new()
	t.learn(&"gd_vigor", 5)
	t.learn(&"gd_vigor", 5)
	t.respec()
	assert_eq(t.points_available(5), 4)
	assert_eq(t.rank(&"gd_vigor"), 0)

func test_round_trip_drops_bad_entries() -> void:
	var t := SkillTree.new()
	t.learn(&"tr_lungs", 3)
	var u := SkillTree.new()
	u.from_dict(t.to_dict())
	assert_eq(u.rank(&"tr_lungs"), 1)
	u.from_dict({"bogus": 3, "tr_lungs": 999, "sw_edge": "x"})
	assert_eq(u.rank(&"tr_lungs"), 5, "clamped to max rank")
	assert_eq(u.rank(&"bogus"), 0)

func test_whole_tree_fits_in_level_999() -> void:
	var total := 0
	for id in SkillTree.NODES:
		total += SkillTree.NODES[id]["max"]
		for req in SkillTree.NODES[id].get("req", []):
			assert_true(SkillTree.NODES.has(req[0]), "prereq exists: %s" % req[0])
	assert_true(total <= 998, "all ranks reachable by Lv999 (%d)" % total)

func test_level_cap_999() -> void:
	var s := PlayerStats.new()
	assert_eq(PlayerStats.MAX_LEVEL, 999)
	s.level = 998
	s.gain_exp(PlayerStats.exp_to_next(998) + 10)
	assert_eq(s.level, 999)
	s.gain_exp(1000000)
	assert_eq(s.level, 999)
	assert_eq(s.xp, 0, "no xp piles up at the cap")
	assert_true(PlayerStats.exp_to_next(500) > PlayerStats.exp_to_next(60))

func test_hp_multiplier_raises_max_hp() -> void:
	var s := PlayerStats.new()
	var base := s.max_hp()
	s.hp_mult = 1.5
	assert_eq(s.max_hp(), roundi(base * 1.5))
