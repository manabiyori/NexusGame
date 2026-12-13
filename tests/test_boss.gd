extends TestCase

func _brain(site := &"big_forest") -> BossBrain:
	return BossBrain.new(BossDB.get_boss(site))

func _run_until(b: BossBrain, ev: StringName, dist := 3.0, limit := 30.0) -> bool:
	var t := 0.0
	while t < limit:
		if b.update(0.05, dist) == ev:
			return true
		t += 0.05
	return false

func test_every_big_site_has_a_boss_with_power_and_gear() -> void:
	var powers := {}
	for sid in [&"big_forest", &"big_meadow", &"big_river", &"big_highland"]:
		var d := BossDB.get_boss(sid)
		assert_true(not d.is_empty(), String(sid))
		assert_true(Powers.NAMES.has(d["power"]), String(sid))
		assert_true(ItemDB.has(d["gear"]), String(d["gear"]))
		assert_true(d["p1"].size() >= 2 and d["p2"].size() >= 1)
		powers[d["power"]] = true
	assert_eq(powers.size(), 4, "each boss gives a different power")
	assert_true(ItemDB.has(BossDB.ALL_FOUR_GEAR))

func test_bosses_get_stronger_deeper_in() -> void:
	var prev := 0
	for sid in [&"big_forest", &"big_meadow", &"big_river", &"big_highland"]:
		var hp: int = BossDB.get_boss(sid)["hp"]
		assert_true(hp > prev, String(sid))
		prev = hp

func test_sleeps_until_woken() -> void:
	var b := _brain()
	assert_eq(b.update(1.0, 2.0), &"")
	assert_eq(b.state, BossBrain.State.SLEEP)
	b.wake()
	assert_eq(b.state, BossBrain.State.CHASE)

func test_telegraphs_then_acts() -> void:
	var b := _brain()
	b.wake()
	assert_true(_run_until(b, &"windup"), "winds up near the player")
	assert_eq(b.state, BossBrain.State.WINDUP)
	assert_true(b.timer > 0.4, "the telegraph lasts long enough to react")
	assert_true(_run_until(b, &"act"))

func test_phase_two_once_at_half_hp() -> void:
	var b := _brain()
	b.wake()
	assert_true(not b.on_hp(600, 1000))
	assert_eq(b.phase, 1)
	assert_true(b.on_hp(500, 1000), "turns at half")
	assert_eq(b.phase, 2)
	assert_eq(b.state, BossBrain.State.ROAR)
	assert_true(not b.on_hp(300, 1000), "only once")

func test_phase_two_adds_attacks_and_is_faster() -> void:
	var b := _brain()
	b.wake()
	var kinds1 := {}
	for i in 8:
		kinds1[b.next_attack()["kind"]] = true
	var w1 := b.windup_of(b.next_attack())
	b.on_hp(100, 1000)
	var kinds2 := {}
	for i in 12:
		kinds2[b.next_attack()["kind"]] = true
	assert_true(kinds2.size() > kinds1.size(), "new moves in phase two")
	var a := {"kind": &"slam", "windup": 1.0}
	b.phase = 1
	var slow := b.windup_of(a)
	b.phase = 2
	assert_true(b.windup_of(a) < slow)
	assert_true(w1 > 0.0)

func test_dead_brain_does_nothing() -> void:
	var b := _brain()
	b.wake()
	b.die()
	assert_eq(b.update(1.0, 1.0), &"")
	assert_eq(b.state, BossBrain.State.DEAD)
