extends TestCase
## 4-6 忘却都市: monsters, the guardian 名なしの守衛, 忘れ路の地下 and its guardian, items, the
## smithy, chests, saving (old saves too), naming, the chronicle and entry.

func test_city_is_open() -> void:
	assert_true(&"city" in RealmData.ENABLED)
	assert_true(&"sky" in RealmData.ENABLED)

func test_monsters() -> void:
	for id in [&"nameless", &"gearwarden"]:
		assert_true(id in MonsterDB.ids())
		assert_true(id in MonsterDB.REALM)
		assert_true(not id in MonsterDB.OVERWORLD)
		assert_true(id in StudyData.SPECIES)
		var b: Dictionary = MonsterDB.BASE[id]
		assert_true(ItemDB.has(b["drop"]))
		var s := MonsterDB.spec(id, 6)
		assert_true(s.hp > 0 and s.speed > 0.0 and s.windup > 0.0 and s.attack_range > 0.0)
		assert_true(not s.tameable)
		var v := MonsterVisuals.build(id, 6)
		for k in ["root", "parts", "tint", "height", "radius"]:
			assert_true(v.has(k), k)
		assert_true(v["parts"].has("body"))
		v["root"].free()
	assert_eq(MonsterDB.spec(&"nameless", 6).hp, 193)
	assert_eq(MonsterDB.spec(&"gearwarden", 6).attack, 72)
	var g := MonsterVisuals.build(&"gearwarden", 6)
	for k in ["arm_l", "arm_r", "gear"]:
		assert_true(g["parts"].has(k), k)
	g["root"].free()
	var n := MonsterVisuals.build(&"nameless", 6)
	assert_true(n["parts"].has("cloth"))
	n["root"].free()

func test_guardian() -> void:
	var d := BossDB.get_boss(&"realm_city")
	for k in ["hp", "attack", "defense", "xp", "coins", "speed", "radius", "height", "box", "box_z", "gear", "color", "p1", "p2"]:
		assert_true(d.has(k), k)
	assert_eq(d["name"], "名なしの守衛")
	assert_eq(d["hp"], 6000)
	assert_eq(d["power"], &"")
	assert_eq(d["gear"], &"namegiver_blade")
	assert_eq(d["gear2"], &"weaver_robe")
	var v := BossVisuals.build(d["id"])
	for k in ["body", "head", "arms", "orbit", "light"]:
		assert_true(v["parts"].has(k), k)
	v["root"].free()
	var b := Boss.create(&"realm_city", Vector3.ZERO, null)
	assert_eq(b.display_name(), "名なしの守衛")
	b.free()

func test_city_dungeon() -> void:
	var s := DungeonSites.city_site()
	assert_eq(s["id"], DungeonSites.CITY_ID)
	assert_eq(s["realm"], &"city")
	assert_true(s["big"])
	assert_true(DungeonFloor.THEMES.has(s["biome"]))
	assert_true(DungeonRun.SPECIES.has(s["biome"]))
	for sp in DungeonRun.SPECIES[s["biome"]]:
		assert_true(MonsterDB.BASE.has(sp))
	assert_true(s["origin"].distance_to(DungeonSites.sky_site()["origin"]) > 300.0)
	for k in RealmData.KINDS:
		assert_true(s["origin"].distance_to(RealmData.origin(k)) > 3000.0)
	assert_eq(DungeonSites.realm_site(DungeonSites.CITY_ID)["name"], DungeonSites.CITY_NAME)
	var d := BossDB.get_boss(DungeonSites.CITY_ID)
	assert_eq(d["name"], "千糸の綴じ手")
	assert_eq(d["power"], &"")
	assert_true(ItemDB.has(d["gear"]))
	var v := BossVisuals.build(d["id"])
	for k in ["body", "head", "legs", "light"]:
		assert_true(v["parts"].has(k), k)
	v["root"].free()
	var b := Boss.create(DungeonSites.CITY_ID, Vector3.ZERO, null)
	assert_eq(b.display_name(), "千糸の綴じ手")
	b.free()
	assert_eq(HistoryText.body({"kind": "milestone", "data": {"what": "boss", "id": "big_city"}}), "忘れ路の地下の主を倒した")
	var loot := DungeonLoot.roll(s, true, 9)
	for id in loot["items"]:
		assert_true(ItemDB.has(id))
	# the threads to light: like the wind stones of the sky dungeon
	assert_true(not DungeonRun.seal_opens(true, 1))
	assert_true(DungeonRun.seal_opens(true, 0))

func test_items_order() -> void:
	var atk := func(id): return ItemDB.get_item(id).attack
	var dfn := func(id): return ItemDB.get_item(id).defense
	assert_true(atk.call(&"crystalwing_blade") < atk.call(&"cloudcrane_blade"))
	assert_true(atk.call(&"cloudcrane_blade") < atk.call(&"namegiver_blade"))
	assert_eq(atk.call(&"namegiver_blade"), 62)
	assert_eq(dfn.call(&"weaver_robe"), 48)
	assert_true(atk.call(&"weaver_needle") < atk.call(&"namegiver_blade"))
	assert_true(dfn.call(&"mended_mail") < dfn.call(&"weaver_robe"))
	assert_true(dfn.call(&"mended_mail") < dfn.call(&"threadbound_mail") and dfn.call(&"threadbound_mail") < dfn.call(&"weaver_robe"))
	for id in [&"lore_thread", &"old_gear"]:
		assert_eq(ItemDB.get_item(id).kind, &"material")
	assert_eq(ItemDB.get_item(&"old_gear").sell, 40)
	assert_true(WeaponVisual.LOOKS.has(&"namegiver_blade"))
	assert_true(OutfitDb.OUTFITS.has(&"weaver_robe"))

func test_craft() -> void:
	assert_true(&"weaver_needle" in RealmCraft.for_shop(&"weapons"))
	assert_true(&"mended_mail" in RealmCraft.for_shop(&"armor"))
	var inv := Inventory.new()
	inv.coins = 2000
	assert_true(RealmCraft.why_not(&"weaver_needle", inv).contains("ほつれた編み糸 あと8"))
	inv.add(&"lore_thread", 8)
	inv.add(&"old_gear", 5)
	assert_eq(RealmCraft.why_not(&"weaver_needle", inv), "")
	assert_true(RealmCraft.make(&"weaver_needle", inv))
	assert_eq(inv.count(&"weaver_needle"), 1)
	assert_eq(inv.count(&"lore_thread"), 0)
	assert_eq(inv.coins, 1300)
	inv.add(&"lore_thread", 8)
	inv.add(&"old_gear", 6)
	inv.coins = 10
	assert_eq(RealmCraft.why_not(&"mended_mail", inv), "晶貨が足りない")

func test_loot() -> void:
	var a := RealmLoot.roll(&"city", false, 6, 5)
	assert_eq(a, RealmLoot.roll(&"city", false, 6, 5))
	assert_true(a["coins"] >= 14 * 6)
	var big := RealmLoot.roll(&"city", true, 7, 11)
	assert_true(&"forest_elixir" in big["items"])
	var a1 := RealmLoot.archive(&"a1")
	assert_eq(a1["coins"], 1500)
	assert_eq(a1["items"].count(&"forest_elixir"), 3)
	var a2 := RealmLoot.archive(&"a2")
	assert_eq(a2["items"].count(&"lore_thread"), 6)
	assert_eq(a2["items"].count(&"old_gear"), 3)
	var a3 := RealmLoot.archive(&"a3", func(_g): return false)
	assert_eq(a3["coins"], 3000)
	assert_true(&"weaver_needle" in a3["items"])
	var a3b := RealmLoot.archive(&"a3", func(g): return g == &"weaver_needle")
	assert_true(&"mended_mail" in a3b["items"])
	var a3c := RealmLoot.archive(&"a3", func(_g): return true)
	assert_eq(a3c["coins"], 3800)
	assert_eq(a3c["items"].size(), 2)

func test_fragments_of_the_city() -> void:
	assert_eq(Studies.fragment_for_realm(&"P2"), &"frag_15")
	assert_eq(Studies.fragment_for_realm(&"city_archive"), &"frag_16")
	assert_eq(StudyData.fragment(&"frag_15")["need_lv"], 8)
	var st := Studies.new()
	assert_true(st.on_stele(&"P1"))
	assert_true(not st.on_stele(&"P1"), "the first time only")

func test_progress_round_trip() -> void:
	var a := RealmProgress.new()
	a.state(&"city")["found"] = true
	a.state(&"city")["entered"] = true
	for k in [["steles", &"P1"], ["steles", &"R1"], ["seals", &"root"], ["levers", &"water"], ["chests", &"r_climb"], ["finds", &"city_workshop"]]:
		assert_true(a.add_to(&"city", k[0], k[1]))
	assert_true(not a.add_to(&"city", "steles", &"P1"), "no doubles")
	a.state(&"city")["archive"] = true
	a.state(&"city")["boss_kills"] = 1
	a.state(&"city")["cleared"] = true
	a.add_mark(&"city")
	a.named = "kazemusubi"
	var b := RealmProgress.new()
	b.from_data(JSON.parse_string(JSON.stringify(a.to_data())))
	assert_eq(b.to_data(), a.to_data())
	assert_eq(b.state(&"city")["steles"], [&"P1", &"R1"])
	assert_eq(b.state(&"city")["seals"], [&"root"])
	assert_eq(b.state(&"city")["start"], &"plaza")
	assert_eq(b.named, "kazemusubi")
	assert_true(b.state(&"city")["archive"])

func test_progress_survives_bad_values() -> void:
	var b := RealmProgress.new()
	b.from_data({"r": {"city": {"steles": ["P1", "Z9", 4], "seals": ["root", "fire"], "levers": [1, "water", "moon"],
		"chests": ["core", "s1"], "start": "nowhere", "archive": "yes", "boss_kills": -3}}, "named": "who"})
	var st := b.state(&"city")
	assert_eq(st["steles"], [&"P1"])
	assert_eq(st["seals"], [&"root"])
	assert_eq(st["levers"], [&"water"])
	assert_eq(st["chests"], [&"core"])
	assert_eq(st["start"], &"plaza")
	assert_eq(st["archive"], false)
	assert_eq(st["boss_kills"], 0)
	assert_eq(b.named, "")

## A save from 4-5 (the sky only, no city keys) and one from before the realms.
func test_old_saves() -> void:
	var b := RealmProgress.new()
	b.from_data({"v": 1, "r": {"sky": {"found": true, "entered": true, "chests": ["s1"]}}, "marks": ["sky"], "seen": ["elder_sky"]})
	assert_eq(b.state(&"city")["steles"], [])
	assert_eq(b.state(&"city")["seals"], [])
	assert_eq(b.state(&"sky")["chests"], [&"s1"])
	assert_true(b.has_mark(&"sky"))
	var c := RealmProgress.new()
	c.from_data(null)
	assert_eq(c.state(&"city")["entered"], false)
	assert_eq(c.left_count(), 3)

func test_names_and_chronicle() -> void:
	assert_eq(RealmProgress.NAMES, [&"yunagi", &"kazemusubi", &"kaeribi"])
	assert_eq(NameMenu.CHOICES.size(), 3)
	for c in NameMenu.CHOICES:
		assert_true(StringName(c[0]) in RealmProgress.NAMES)
		assert_eq(HistoryText.CITY_NAMES[String(c[0])], c[1])
	assert_eq(HistoryText.body({"kind": "milestone", "data": {"what": "realm_enter", "id": "city"}}), "名のない門をくぐり、忘却都市に入った")
	assert_eq(HistoryText.body({"kind": "milestone", "data": {"what": "realm_name", "id": "yunagi"}}), "名のない都に『夕凪の都』と名をつけた")
	assert_eq(NameMenu.city_name("kaeribi"), "還り灯の都")
	assert_eq(NameMenu.city_name(""), "")

func test_entry_needs_four_powers_and_archaeology() -> void:
	var p := Powers.new()
	var s := Studies.new()
	for id in Powers.CORE:
		p.grant(id)
	s.set_level(&"archaeo", 5)
	assert_true(RealmRules.can_enter(&"city", p, s)["ok"])
	s.set_level(&"archaeo", 4)
	assert_true(not RealmRules.can_enter(&"city", p, s)["ok"])

## Reading: Lv too low → unreadable (the stele says which level); the first read gives archaeology.
func test_stele_reading_rules() -> void:
	var s := Studies.new()
	s.set_level(&"archaeo", 5)
	assert_eq(CityRealm.read_problem(&"P1", s), "")
	assert_eq(CityRealm.read_problem(&"P2", s), "読めない古い文字（考古学 Lv8）")
	s.set_level(&"archaeo", 8)
	assert_eq(CityRealm.read_problem(&"P2", s), "")
	assert_eq(CityRealm.read_problem(&"A1", s), "読めない古い文字（考古学 Lv10）")
