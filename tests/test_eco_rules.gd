extends TestCase
## 4-4 生態系の補正：体つき・人慣れ・季節・主が魔物の数値と名前にどう効くか。キャンプの数。

func _base(id := &"mossling", tier := 2) -> MonsterSpec:
	return MonsterDB.spec(id, tier)

func _same(a: MonsterSpec, b: MonsterSpec) -> void:
	for k in ["hp", "attack", "defense", "xp", "coins", "drop_chance", "speed", "notice", "windup", "scale"]:
		assert_eq(a.get(k), b.get(k), k)

func test_zero_changes_nothing() -> void:
	var s := EcoRules.apply(_base(), 0.0, 0.0, 1)
	_same(s, _base())
	assert_eq(s.form, &"base")
	assert_eq(s.prefix, "")

func test_big() -> void:
	var b := _base(&"thornback", 3)
	var s := EcoRules.apply(_base(&"thornback", 3), 1.0, 0.0, 1)
	assert_eq(s.hp, roundi(b.hp * 1.2))
	assert_eq(s.attack, roundi(b.attack * 1.2))
	assert_eq(s.xp, roundi(b.xp * 1.3))
	assert_eq(s.coins, Vector2i(roundi(b.coins.x * 1.3), roundi(b.coins.y * 1.3)))
	assert_near(s.drop_chance, b.drop_chance + 0.10)
	assert_near(s.scale, 1.25)
	assert_near(s.speed, b.speed)
	assert_eq(s.form, &"big")
	assert_eq(s.prefix, "大・")

func test_small() -> void:
	var b := _base()
	var s := EcoRules.apply(_base(), -1.0, 0.0, 1)
	assert_eq(s.hp, roundi(b.hp * 0.8))
	assert_eq(s.xp, b.xp)
	assert_near(s.drop_chance, b.drop_chance - 0.08)
	assert_near(s.speed, b.speed * 1.15)
	assert_near(s.notice, b.notice * 1.2)
	assert_near(s.scale, 0.85)
	assert_eq(s.form, &"small")
	assert_eq(s.prefix, "小・")

func test_tame_is_not_a_cheat() -> void:
	var b := _base()
	var s := EcoRules.apply(_base(), 0.0, 1.0, 1)
	assert_near(s.notice, b.notice * 0.7)
	assert_near(s.windup, b.windup * 1.3)
	assert_eq(s.hp, b.hp)
	assert_eq(s.attack, b.attack)
	assert_near(s.drop_chance, b.drop_chance)
	assert_eq(s.form, &"tame")
	var both := EcoRules.apply(_base(), 0.6, 0.6, 1)
	assert_eq(both.prefix, "大・なれ・")
	assert_eq(EcoRules.label(both), "大・なれ・苔玉")

func test_form_edges() -> void:
	assert_eq(EcoRules.form_of(0.49, 0.0, false), &"base")
	assert_eq(EcoRules.form_of(0.5, 0.0, false), &"big")
	assert_eq(EcoRules.form_of(-0.5, 0.0, false), &"small")
	assert_eq(EcoRules.form_of(0.0, 0.5, false), &"tame")
	assert_eq(EcoRules.form_of(0.0, 0.0, true), &"nushi")

func test_limits() -> void:
	var tiny := MonsterSpec.new()
	tiny.id = &"mossling"
	tiny.hp = 1
	tiny.attack = 1
	tiny.drop_chance = 0.88
	var s := EcoRules.apply(tiny, -1.0, 0.0, 1)
	assert_eq(s.hp, 1)
	assert_eq(s.attack, 1)
	var t2 := MonsterSpec.new()
	t2.id = &"mossling"
	t2.drop_chance = 0.88
	assert_near(EcoRules.apply(t2, 1.0, 0.0, 0).drop_chance, 0.9, 0.0001, "≤ 0.9")
	var t3 := MonsterSpec.new()
	t3.id = &"mossling"
	t3.drop_chance = 0.06
	assert_near(EcoRules.apply(t3, -1.0, 0.0, 1).drop_chance, 0.05, 0.0001, "≥ 0.05")

func test_seasons() -> void:
	var b := _base()
	assert_near(EcoRules.apply(_base(), 0.0, 0.0, 0).drop_chance, b.drop_chance + 0.05, 0.0001, "芽吹き: mossling in season")
	assert_near(EcoRules.apply(_base(), 0.0, 0.0, 3).notice, b.notice * 0.9, 0.0001, "静まり")

func test_nushi() -> void:
	var b := _base(&"mossling", 3)
	var s := EcoRules.apply(_base(&"mossling", 3), 1.0, 0.0, 1, true)
	assert_eq(s.hp, roundi(roundi(b.hp * 1.2) * 2.0))
	assert_eq(s.attack, roundi(roundi(b.attack * 1.2) * 1.25))
	assert_eq(s.xp, roundi(b.xp * 1.3) * 3)
	assert_near(s.scale, 1.25 * 1.3)
	assert_true(s.nushi)
	assert_eq(s.form, &"nushi")
	assert_eq(EcoRules.label(s), "主・苔玉")
	assert_true(EcoRules.nushi_allowed(Vector3(200, 0, 0), 2))
	assert_true(not EcoRules.nushi_allowed(Vector3(100, 0, 0), 2), "near the village")
	assert_true(not EcoRules.nushi_allowed(Vector3(150, 0, 0), 1), "first ring")

func test_camp_count() -> void:
	assert_eq(EcoRules.camp_count(2, 1.0, 0.99), 2, "p=1: as before")
	assert_eq(EcoRules.camp_count(3, 1.0, 0.0), 3)
	assert_eq(EcoRules.camp_count(2, 1.5, 0.5), 3)
	assert_eq(EcoRules.camp_count(3, 1.5, 0.0), 3, "at most 3")
	assert_eq(EcoRules.camp_count(1, 0.1, 0.5), 0)
	assert_eq(EcoRules.camp_count(1, 0.1, 0.05), 1)
	assert_eq(EcoRules.camp_count(2, 0.3, 0.7), 0)
	assert_eq(EcoRules.camp_count(2, 0.3, 0.55), 1)
	assert_eq(EcoRules.camp_count(2, 0.3, 0.61), 0)
	assert_eq(EcoRules.camp_count(2, 0.3, 0.1), 1)

func test_traits_snapshot() -> void:
	var s := EcoRules.apply(_base(), 0.734, 0.512, 1)
	s.region = 12
	var t := EcoRules.traits(s)
	assert_near(t["v"], 0.73)
	assert_near(t["m"], 0.51)
	assert_eq(t["reg"], 12)
	assert_eq(t["form"], "big")
	assert_eq(t["nushi"], false)
	assert_eq(EcoRules.traits(_base()), {}, "dungeon / old: no traits")
