extends TestCase

func _brain(id := &"mossling") -> MonsterBrain:
	return MonsterBrain.new(MonsterDB.spec(id, 1), Vector3.ZERO)

func test_idle_until_player_is_noticed() -> void:
	var b := _brain()
	b.update(0.1, Vector3.ZERO, Vector3(50, 0, 0), true)
	assert_eq(b.state, MonsterBrain.State.IDLE)
	b.update(0.1, Vector3.ZERO, Vector3(b.spec.notice - 1.0, 0, 0), true)
	assert_eq(b.state, MonsterBrain.State.CHASE)

func test_winds_up_then_strikes_once_then_recovers() -> void:
	var b := _brain()
	var near := Vector3(b.spec.attack_range - 0.2, 0, 0)
	b.update(0.1, Vector3.ZERO, near, true) # notice
	b.update(0.1, Vector3.ZERO, near, true) # in range -> windup
	assert_eq(b.state, MonsterBrain.State.WINDUP)
	var strikes := 0
	for i in int(b.spec.windup / 0.05) + 2:
		if b.update(0.05, Vector3.ZERO, near, true) == &"strike":
			strikes += 1
	assert_eq(strikes, 1)
	assert_eq(b.state, MonsterBrain.State.RECOVER)

func test_gives_up_beyond_leash_and_goes_home() -> void:
	var b := _brain()
	b.update(0.1, Vector3.ZERO, Vector3(5, 0, 0), true)
	var far_from_home := Vector3(b.spec.leash + 5.0, 0, 0)
	b.update(0.1, far_from_home, far_from_home + Vector3(3, 0, 0), true)
	assert_eq(b.state, MonsterBrain.State.RETURN)
	assert_true(b.move_target(far_from_home, Vector3.ZERO).is_equal_approx(Vector3.ZERO), "heads home")
	b.update(0.1, Vector3(0.5, 0, 0), Vector3(200, 0, 0), true)
	assert_eq(b.state, MonsterBrain.State.IDLE)

func test_being_hit_from_afar_starts_a_chase() -> void:
	var b := _brain()
	b.hurt()
	assert_eq(b.state, MonsterBrain.State.CHASE)

func test_stops_chasing_a_dead_player() -> void:
	var b := _brain()
	b.update(0.1, Vector3.ZERO, Vector3(3, 0, 0), true)
	b.update(0.1, Vector3.ZERO, Vector3(3, 0, 0), false)
	assert_eq(b.state, MonsterBrain.State.RETURN)

func test_ranged_monster_attacks_from_farther() -> void:
	assert_true(MonsterDB.spec(&"sporelamp", 1).attack_range > MonsterDB.spec(&"thornback", 1).attack_range + 4.0)

func test_monsters_far_from_the_village_are_stronger() -> void:
	var near := MonsterDB.spec(&"thornback", MonsterDB.tier_at(Vector3(80, 0, 0)))
	var far := MonsterDB.spec(&"thornback", MonsterDB.tier_at(Vector3(450, 0, 300)))
	assert_true(far.hp > near.hp and far.attack > near.attack and far.xp > near.xp)

func test_every_species_has_sane_numbers() -> void:
	for id in MonsterDB.ids():
		var s := MonsterDB.spec(id, 1)
		assert_true(s.name != "" and s.hp > 0 and s.attack > 0 and s.xp > 0, String(id))
		assert_true(ItemDB.has(s.drop), "%s drop exists" % id)
