extends TestCase
## 4-4 生態系の進化：地域、数、体つき、人慣れ、季節、主、保存。

const M := 0
const T := 1
const S := 2

func _st(visit := [10]) -> EcoState:
	var s := EcoState.new()
	for r in visit:
		s.visit(r)
	return s

# --- regions -------------------------------------------------------------------------------

func test_region_numbers() -> void:
	assert_eq(EcoData.region(-512, -512), 0)
	assert_eq(EcoData.region(511.9, 511.9), 63)
	assert_eq(EcoData.region(9999, -9999), 7)
	assert_eq(EcoData.region(0.5, 0.5), 36)
	assert_eq(EcoData.region(-0.5, -0.5), 27)
	var c := EcoData.region_center(36)
	assert_near(c.x, 64.0)
	assert_near(c.z, 64.0)
	assert_eq(EcoData.neighbors(0).size(), 3, "corner: 3 neighbours")
	assert_eq(EcoData.neighbors(27).size(), 8)

func test_initial_and_unvisited_never_change() -> void:
	var s := _st([])
	for i in 200:
		s.step(0.2)
	for r in 64:
		for k in 3:
			assert_near(s.p_of(r, k), 1.0)
			assert_near(s.v_of(r, k), 0.0)
			assert_near(s.m_of(r, k), 0.0)

# --- numbers (p) -------------------------------------------------------------------------

func test_kill_lowers_p_with_a_floor() -> void:
	var s := _st()
	s.on_kill(10, M)
	assert_near(s.p_of(10, M), 0.9)
	assert_near(s.h_of(10, M), 1.0)
	assert_near(s.q_of(10, M), 0.0)
	for i in 30:
		s.on_kill(10, M)
	assert_near(s.p_of(10, M), 0.1, 0.0001, "never below 0.10")

func test_p_recovers_toward_k_and_step_is_capped() -> void:
	var s := _st()
	s.season_override = 1 # 盛り: mossling not in season
	for i in 12:
		s.on_kill(10, M)
	var before := s.p_of(10, M)
	s.step(5.0) # capped to 0.2 days
	var once := s.p_of(10, M) - before
	assert_true(once > 0.0 and once < 0.06, "one capped step %.3f" % once)
	for i in 400:
		s.step(0.05)
	assert_true(s.p_of(10, M) > 1.0 and s.p_of(10, M) <= 1.5, "recovers (and grows when left): %.2f" % s.p_of(10, M))

func test_left_alone_k_is_one_and_a_half() -> void:
	var s := _st()
	s.season_override = 0 # 芽吹き: mossling ×1.2 -> keep it simple: look at sporelamp
	s.set_q(10, S, 5.0)
	assert_near(s.k_of(10, S), 1.5, 0.001)
	s.set_q(10, S, 1.0)
	assert_near(s.k_of(10, S), 1.0, 0.001)

func test_food_chain() -> void:
	var s := _st()
	s.season_override = 1
	s.set_p(10, M, 0.2)
	assert_near(s.k_of(10, T), 0.6 + 0.4 * 0.2, 0.001, "few mosslings: fewer thornbacks")
	s.set_p(10, M, 1.0)
	s.set_p(10, T, 1.5)
	assert_near(s.k_of(10, M), 0.9, 0.001, "many thornbacks: fewer mosslings")
	s.set_p(10, T, 0.1)
	assert_near(s.k_of(10, M), 1.1, 0.001, "clamped at 1.1")

func test_seasons() -> void:
	var s := EcoState.new()
	assert_eq(s.season(), 0)
	s.clock = EcoData.SEASON_DAYS * EcoData.DAY
	assert_eq(s.season(), 1)
	s.clock = EcoData.SEASON_DAYS * EcoData.DAY * 3.5
	assert_eq(s.season(), 3)
	s.clock = EcoData.SEASON_DAYS * EcoData.DAY * 4.0
	assert_eq(s.season(), 0)
	s.visit(10)
	s.season_override = 2 # 実り: thornback
	assert_near(s.k_of(10, T), 1.2 * (0.6 + 0.4), 0.001)
	s.season_override = 3 # 静まり
	assert_near(s.k_of(10, S), 0.85, 0.001)

func test_advance_steps_every_minute_with_time_scale() -> void:
	var s := _st()
	s.on_kill(10, S)
	s.advance(59.0)
	assert_near(s.q_of(10, S), 0.0)
	s.advance(1.0)
	assert_near(s.q_of(10, S), 0.05, 0.0001)
	s.time_scale = 2.0
	s.advance(30.0)
	assert_near(s.q_of(10, S), 0.10, 0.0001, "TIME_SCALE speeds the clock")

# --- build (v) ----------------------------------------------------------------------------

func test_hunting_shrinks() -> void:
	var s := _st()
	s.set_h(10, M, 3.0)
	s.step(0.2)
	assert_true(s.v_of(10, M) >= 0.0, "h below H_START: no shrinking")
	for i in 300:
		s.set_h(10, M, 20.0)
		s.set_q(10, M, 0.0) # still hunted: no quiet days
		s.step(0.2)
	assert_near(s.v_of(10, M), -1.0, 0.0001, "stops at -1")

func test_left_alone_grows_and_returns() -> void:
	var s := _st()
	s.set_q(10, S, 1.5)
	s.step(0.1)
	assert_near(s.v_of(10, S), 0.0, 0.0001, "q < 2: not yet")
	for i in 400:
		s.step(0.2)
	assert_near(s.v_of(10, S), 1.0, 0.0001, "stops at +1")
	var s2 := _st()
	s2.set_v(10, M, 0.5)
	s2.set_q(10, M, 0.0)
	s2.step(0.2)
	assert_near(s2.v_of(10, M), 0.49, 0.0001, "back toward 0 at 0.05 a day")

func test_killing_a_big_one() -> void:
	var s := _st()
	s.set_v(10, T, 0.6)
	s.on_kill(10, T)
	assert_near(s.v_of(10, T), 0.55, 0.0001)
	s.set_v(10, T, 0.2)
	s.on_kill(10, T)
	assert_near(s.v_of(10, T), 0.2, 0.0001)

func test_tiercap() -> void:
	var s := _st()
	s.set_v(10, M, 1.0)
	assert_near(s.vv(10, M, 1), 0.5)
	assert_near(s.vv(10, M, 2), 0.9)
	assert_near(s.vv(10, M, 3), 1.0)
	assert_near(s.vv(10, M, 4), 1.0)

# --- people (m) ---------------------------------------------------------------------------

func test_release_best_friend_tames_the_area() -> void:
	var s := _st([10])
	s.on_released(&"mossling", 20, 80.0, 0)
	assert_near(s.p_of(20, M), 1.1, 0.0001, "released at its home: more")
	assert_near(s.m_of(0, M), 0.2, 0.0001, "base region")
	assert_near(s.m_of(1, M), 0.1, 0.0001, "neighbour")
	assert_near(s.m_of(9, M), 0.1, 0.0001)
	assert_near(s.m_of(0, T), 0.0, 0.0001, "only its species")
	s.on_released(&"thornback", 20, 50.0, 0)
	assert_near(s.m_of(0, T), 0.0, 0.0001, "not best friends: no change")
	assert_near(s.p_of(20, T), 1.1, 0.0001)

func test_m_targets() -> void:
	var s := _st([27, 5])
	s.base_region = 5
	s.base_pieces = 400
	for i in 100:
		s.step(0.2)
	assert_near(s.m_of(27, M), 0.3, 0.0001, "village")
	assert_near(s.m_of(5, M), 0.4, 0.0001, "base (capped)")
	s.set_m(5, T, 1.0)
	s.step(0.2)
	assert_near(s.m_of(5, T), 1.0 - 0.03 * 0.2, 0.0001, "above target: down")

func test_tamed_lowers_p() -> void:
	var s := _st()
	s.on_tamed(10, M)
	assert_near(s.p_of(10, M), 0.95, 0.0001)
	var s2 := _ready_state()
	for i in 12:
		s2.step(0.2)
	assert_true(s2.nushi_ready(9, M))
	s2.on_tamed(9, M, true)
	assert_true(not s2.nushi_ready(9, M), "a calmed 主 does not come straight back")

# --- the 主 --------------------------------------------------------------------------------

func _ready_state() -> EcoState:
	var s := _st([9]) # region 9: tier 3 at its centre
	s.set_v(9, M, 1.0)
	s.set_p(9, M, 1.2)
	s.set_q(9, M, 5.0)
	return s

func test_nushi_needs_two_days() -> void:
	var s := _ready_state()
	assert_true(MonsterDB.tier_at(EcoData.region_center(9)) >= 3)
	for i in 9:
		s.step(0.2)
		s.set_p(9, M, 1.2)
	assert_true(not s.nushi_ready(9, M), "1.8 days")
	s.step(0.2)
	s.step(0.05)
	assert_true(s.nushi_ready(9, M), "2 days")

func test_nushi_conditions_each_matter() -> void:
	for broken in ["v", "p", "q"]:
		var s := _ready_state()
		for i in 12:
			if broken == "v":
				s.set_v(9, M, 0.5)
			elif broken == "p":
				s.set_p(9, M, 0.9)
			else:
				s.set_q(9, M, 0.0)
			s.step(0.2)
		assert_true(not s.nushi_ready(9, M), "missing " + broken)

func test_nushi_down_rests_the_land() -> void:
	var s := _ready_state()
	for i in 12:
		s.step(0.2)
	assert_true(s.nushi_ready(9, M))
	s.on_kill(9, M, true)
	assert_true(not s.nushi_ready(9, M))
	assert_true(s.v_of(9, M) <= 0.4 + 0.0001, "v -0.6 (and -0.05)")
	s.set_v(9, M, 1.0)
	s.set_q(9, M, 5.0)
	for i in 20:
		s.step(0.2)
		s.set_v(9, M, 1.0)
		s.set_p(9, M, 1.2)
		s.set_q(9, M, 5.0)
	assert_true(not s.nushi_ready(9, M), "resting for 5 days")

# --- save ----------------------------------------------------------------------------------

func test_save_round_trip() -> void:
	var s := _ready_state()
	s.visit(3)
	s.on_kill(3, T)
	s.set_m(3, S, 0.4)
	for i in 12:
		s.step(0.2)
	s.see_form(&"mossling", &"big")
	s.firsts.append("xp:mossling:big")
	s.season_seen = 2
	s.clock = 5421.0
	var d = JSON.parse_string(JSON.stringify(s.to_dict()))
	var r := EcoState.new()
	r.from_dict(d)
	assert_near(r.clock, 5421.0)
	assert_eq(r.visited.keys().size(), 2)
	for reg in [3, 9]:
		for k in 3:
			assert_near(r.p_of(reg, k), s.p_of(reg, k), 0.001)
			assert_near(r.v_of(reg, k), s.v_of(reg, k), 0.001)
			assert_near(r.m_of(reg, k), s.m_of(reg, k), 0.001)
			assert_near(r.h_of(reg, k), s.h_of(reg, k), 0.001)
			assert_near(r.q_of(reg, k), s.q_of(reg, k), 0.001)
	assert_true(r.nushi_ready(9, M))
	assert_eq(r.forms_of(&"mossling"), [&"big"])
	assert_eq(r.firsts, ["xp:mossling:big"])
	assert_eq(r.season_seen, 2)

func test_broken_saves_do_not_crash() -> void:
	for bad in [null, "x", 3, {}, {"v": 1, "p": [1, 2]}, {"v": 1, "clock": -5, "p": "no", "visited": [-1, 99, "a", 4]},
			{"v": 1, "sp": ["mossling", "x", "sporelamp"], "p": []}, {"v": 2, "visited": [1]}]:
		var r := EcoState.new()
		r.from_dict(bad)
		assert_true(r.clock >= 0.0)
		assert_near(r.p_of(4, M), 1.0)
	var r2 := EcoState.new()
	var p := []
	p.resize(192)
	p.fill(9.0)
	var v := []
	v.resize(192)
	v.fill(-7.0)
	r2.from_dict({"v": 1, "sp": ["mossling", "thornback", "sporelamp"], "p": p, "vb": v, "visited": [4, 4, 70]})
	assert_near(r2.p_of(4, M), 1.5, 0.0001, "clamped")
	assert_near(r2.v_of(4, M), -1.0, 0.0001, "clamped")
	assert_eq(r2.visited.keys(), [4])
