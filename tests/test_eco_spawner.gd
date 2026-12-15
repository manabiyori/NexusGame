extends TestCase
## 4-4 キャンプと生態系：地域の番号、主の出るキャンプ、宵蛾の数。キャンプの一覧そのものは変わらない。

var gen := TerrainGen.new(GameConfig.NEXUS_SEED)

func _spawner() -> MonsterSpawner:
	var sp := MonsterSpawner.new()
	sp.gen = gen
	sp._camps = MonsterSpawner.camps(gen)
	sp._index_regions()
	return sp

func test_regions_and_nushi_camps() -> void:
	var sp := _spawner()
	var camps := MonsterSpawner.camps(gen)
	assert_eq(sp._camps.size(), camps.size(), "same camp list")
	for i in camps.size():
		assert_eq(sp.region_of(i), EcoData.region(camps[i]["pos"].x, camps[i]["pos"].z))
	assert_true(sp._nushi_camp.size() > 10, "enough places for a 主: %d" % sp._nushi_camp.size())
	for key in sp._nushi_camp:
		var i: int = sp._nushi_camp[key]
		var c: Dictionary = camps[i]
		var parts: PackedStringArray = key.split(":")
		assert_eq(sp.region_of(i), parts[0].to_int())
		assert_eq(EcoData.sp_index(c["species"]), parts[1].to_int())
		assert_true(EcoRules.nushi_allowed(c["pos"], MonsterDB.tier_at(c["pos"])), "not near the village")
	sp.free()

func test_moths_only_at_night_where_lamps_thrive() -> void:
	var sp := _spawner()
	var eco := EcoService.new()
	sp.eco = eco
	var night := [true]
	sp.is_night = func(): return night[0]
	var i := -1
	for k in sp._camps.size():
		if sp._camps[k]["species"] == &"sporelamp":
			i = k
			break
	assert_true(i >= 0)
	var r := sp.region_of(i)
	var s := EcoData.sp_index(&"sporelamp")
	eco.state.set_p(r, s, 1.0)
	assert_eq(sp.moths_wanted(i), 0, "too few lamps")
	eco.state.set_p(r, s, 1.2)
	assert_eq(sp.moths_wanted(i), 1)
	eco.state.set_p(r, s, 1.45)
	assert_eq(sp.moths_wanted(i), 2)
	night[0] = false
	assert_eq(sp.moths_wanted(i), 0, "by day")
	eco.off = true
	night[0] = true
	assert_eq(sp.moths_wanted(i), 0, "--eco-off")
	eco.free()
	sp.free()

func test_make_spec_uses_the_region() -> void:
	var eco := EcoService.new()
	eco.state.set_v(9, 0, 1.0)
	var s := eco.make_spec(&"mossling", 3, 9)
	assert_eq(s.region, 9)
	assert_eq(s.form, &"big")
	assert_eq(s.hp, roundi(MonsterDB.spec(&"mossling", 3).hp * 1.2))
	var plain := eco.make_spec(&"mossling", 3, 10)
	assert_eq(plain.form, &"base")
	eco.off = true
	assert_eq(eco.make_spec(&"mossling", 3, 9).region, -1, "off: as before")
	eco.free()

func test_describe_words() -> void:
	var st := EcoState.new()
	assert_true(EcoService.describe(st, 9, 0).contains("まだ"))
	st.visit(9)
	st.set_v(9, 0, 1.0)
	st.set_p(9, 0, 1.4)
	var w := EcoService.describe(st, 9, 0)
	assert_true(w.contains("とても多い") and w.contains("大きく"), w)
	var d := EcoService.detail(st, 9, 0)
	assert_true(d.contains("数 1.4") and d.contains("原因"), d)
