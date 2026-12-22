extends TestCase
## 4-7 深海領域: monsters, the guardian 深淵の渦殻, 沈み灯の塔 and its guardian, items, the smithy,
## chests, finds and fragments, saving (old saves too), the chronicle, the elder's thanks and the
## water's look.

func test_deep_is_open() -> void:
	assert_eq(RealmData.ENABLED.size(), 3)
	assert_true(&"deep" in RealmData.ENABLED)
	assert_eq(RealmData.NEEDS[&"deep"], &"water_breath")

func test_monsters() -> void:
	for id in [&"needlefin", &"lanternjaw", &"whorlshell"]:
		assert_true(id in MonsterDB.ids())
		assert_true(id in MonsterDB.REALM)
		assert_true(not id in MonsterDB.OVERWORLD)
		assert_true(id in StudyData.SPECIES)
		var b: Dictionary = MonsterDB.BASE[id]
		assert_true(ItemDB.has(b["drop"]))
		var s := MonsterDB.spec(id, 6)
		assert_true(s.hp > 0 and s.speed > 0.0 and s.windup > 0.0 and s.attack_range > 0.0)
		var v := MonsterVisuals.build(id, 6)
		for k in ["root", "parts", "tint", "height", "radius"]:
			assert_true(v.has(k), k)
		assert_true(v["parts"].has("body"))
		v["root"].free()
	assert_true(MonsterDB.spec(&"needlefin", 5).swim)
	assert_true(MonsterDB.spec(&"lanternjaw", 6).swim)
	assert_true(not MonsterDB.spec(&"whorlshell", 6).swim, "the shell walks on the floor")
	var l := MonsterVisuals.build(&"lanternjaw", 6)
	for k in ["jaw", "lure", "bait", "tail"]:
		assert_true(l["parts"].has(k), k)
	l["root"].free()

func test_guardian() -> void:
	var d := BossDB.get_boss(&"realm_deep")
	for k in ["hp", "attack", "defense", "xp", "coins", "speed", "radius", "height", "box", "box_z", "gear", "color", "p1", "p2"]:
		assert_true(d.has(k), k)
	assert_eq(d["name"], "深淵の渦殻")
	assert_eq(d["power"], &"")
	assert_eq(d["gear"], &"tidewarden_mail")
	var v := BossVisuals.build(d["id"])
	for k in ["body", "head", "legs", "core", "shell", "light"]:
		assert_true(v["parts"].has(k), k)
	v["root"].free()
	var b := Boss.create(&"realm_deep", Vector3.ZERO, null)
	assert_eq(b.display_name(), "深淵の渦殻")
	b.free()

func test_deep_dungeon() -> void:
	var s := DungeonSites.deep_site()
	assert_eq(s["id"], DungeonSites.DEEP_ID)
	assert_eq(s["realm"], &"deep")
	assert_true(s["big"])
	assert_eq(DungeonSites.realm_site(DungeonSites.DEEP_ID)["name"], DungeonSites.DEEP_NAME)
	assert_true(DungeonFloor.THEMES.has(s["biome"]))
	for sp in DungeonRun.SPECIES[s["biome"]]:
		assert_true(MonsterDB.BASE.has(sp))
	for other in [DungeonSites.sky_site(), DungeonSites.city_site()]:
		assert_true(s["origin"].distance_to(other["origin"]) > 300.0)
	for k in RealmData.KINDS:
		assert_true(s["origin"].distance_to(RealmData.origin(k)) > 3000.0)
	var r: Dictionary = DungeonRun.REALM_DUNGEON[&"deep"]
	assert_eq(r["act"], "水の弁を開く")
	var d := BossDB.get_boss(DungeonSites.DEEP_ID)
	assert_eq(d["name"], "潮翼の大鱏")
	assert_eq(d["gear"], &"mioakari_blade")
	var v := BossVisuals.build(d["id"])
	for k in ["body", "head", "wing_l", "wing_r", "tail", "light"]:
		assert_true(v["parts"].has(k), k)
	v["root"].free()
	assert_eq(HistoryText.body({"kind": "milestone", "data": {"what": "boss", "id": "big_deep"}}), "沈み灯の塔の主を倒した")

func test_items_order() -> void:
	var atk := func(id): return ItemDB.get_item(id).attack
	var dfn := func(id): return ItemDB.get_item(id).defense
	assert_eq(atk.call(&"tidebone_sword"), 47)
	assert_eq(atk.call(&"mioakari_blade"), 52)
	assert_true(atk.call(&"tidebone_sword") < atk.call(&"cloudcrane_blade"))
	assert_true(atk.call(&"cloudcrane_blade") < atk.call(&"mioakari_blade"))
	assert_true(atk.call(&"mioakari_blade") < atk.call(&"namegiver_blade"))
	assert_eq(dfn.call(&"tidewarden_mail"), 42)
	assert_true(dfn.call(&"abyssscale_mail") < dfn.call(&"tidewarden_mail"))
	for id in [&"thin_fin", &"lure_pearl", &"whorl_shell"]:
		assert_eq(ItemDB.get_item(id).kind, &"material")
	for id in [&"tidebone_sword", &"mioakari_blade"]:
		assert_true(WeaponVisual.LOOKS.has(id), id)
	for id in [&"tidewarden_mail", &"abyssscale_mail"]:
		assert_true(OutfitDb.OUTFITS.has(id), id)

func test_craft_and_loot() -> void:
	var inv := Inventory.new()
	inv.coins = 1000
	assert_true(RealmCraft.why_not(&"tidebone_sword", inv).contains("細い鰭"))
	inv.add(&"thin_fin", 8)
	inv.add(&"whorl_shell", 4)
	assert_true(RealmCraft.make(&"tidebone_sword", inv))
	assert_eq(inv.count(&"tidebone_sword"), 1)
	assert_eq(inv.coins, 500)
	var a := RealmLoot.roll(&"deep", false, 6, 3)
	assert_eq(a, RealmLoot.roll(&"deep", false, 6, 3))
	var big := RealmLoot.roll(&"deep", true, 6, 9)
	for id in big["items"]:
		assert_true(ItemDB.has(id))

func test_finds_and_fragments() -> void:
	assert_eq(RealmFinds.of_kind(&"deep").size(), 6)
	for f in RealmFinds.of_kind(&"deep"):
		assert_true(f["id"] in DeepLayout.find_ids())
		var n := DeepParts.find(f["id"])
		assert_true(n.get_child_count() > 0, String(f["id"]))
		n.free()
	assert_eq(Studies.fragment_for_realm(&"deep_waterclock"), &"frag_13")
	assert_eq(Studies.fragment_for_realm(&"realm_deep"), &"frag_14")

func test_progress_round_trip() -> void:
	var a := RealmProgress.new()
	a.state(&"deep")["found"] = true
	for k in [["shrines", &"dome_b"], ["chests", &"ch_a1"], ["chests", &"boss"], ["finds", &"deep_altar"], ["devices", &"valve"], ["devices", &"door"]]:
		assert_true(a.add_to(&"deep", k[0], k[1]))
	a.state(&"deep")["start"] = &"dome_b"
	a.add_mark(&"deep")
	a.gifted = true
	var b := RealmProgress.new()
	b.from_data(JSON.parse_string(JSON.stringify(a.to_data())))
	assert_eq(b.to_data(), a.to_data())
	assert_eq(b.state(&"deep")["start"], &"dome_b")
	assert_eq(b.state(&"deep")["devices"], [&"valve", &"door"])
	assert_true(b.gifted)

func test_progress_survives_bad_values() -> void:
	var b := RealmProgress.new()
	b.from_data({"r": {"deep": {"shrines": ["dome_a", "dome_z", 3], "chests": ["ch_c1", "s1"], "finds": ["deep_kelp", "sky_x"],
		"devices": ["valve", "moon"], "start": "a1", "boss_kills": -2}}, "gifted": "yes"})
	var st := b.state(&"deep")
	assert_eq(st["shrines"], [&"dome_a"])
	assert_eq(st["chests"], [&"ch_c1"])
	assert_eq(st["finds"], [&"deep_kelp"])
	assert_eq(st["devices"], [&"valve"])
	assert_eq(st["start"], &"dome_a")
	assert_eq(st["boss_kills"], 0)
	assert_true(not b.gifted)

## Saves from 4-5 / 4-6 (no deep keys) load with the deep as new.
func test_old_saves() -> void:
	var b := RealmProgress.new()
	b.from_data({"v": 1, "r": {"sky": {"found": true}, "city": {"steles": ["P1"]}}, "marks": ["sky", "city"]})
	assert_eq(b.state(&"deep")["start"], &"dome_a")
	assert_eq(b.state(&"deep")["devices"], [])
	assert_true(not b.gifted)

func test_chronicle_lines() -> void:
	assert_eq(HistoryText.body({"kind": "milestone", "data": {"what": "realm_enter", "id": "deep"}}).contains("深海領域"), true)
	assert_true(HistoryText.body({"kind": "milestone", "data": {"what": "realm_boss", "id": "deep"}}).contains("深淵の渦殻"))

## The water darkens and closes in with depth; the target follows the hero's height.
func test_water_look() -> void:
	assert_near(DeepRealm.depth_target(-10.0), 0.0)
	assert_near(DeepRealm.depth_target(-45.0), 1.0)
	assert_near(DeepRealm.depth_target(-90.0), 2.0)
	var a := DeepRealm.water_look(0.0)
	var c := DeepRealm.water_look(2.0)
	assert_eq(a.size(), 8)
	assert_true(float(c[7]) < float(a[7]), "the dark sees less far")
	assert_true(float(c[2]) < float(a[2]), "less light below")
	assert_true((c[1] as Color).v < (a[1] as Color).v)

## The elder's thanks: lines from Appendix B-1, 2000 coins.
func test_elder_lines() -> void:
	assert_eq(StoryDirector.ELDER_MARKS.size(), 3)
	assert_eq(StoryDirector.MARKS_GIFT, 2000)
	assert_eq(StoryDirector.ELDER_DEEP.size(), 2)
	assert_true(StoryDirector.ELDER_DEEP[0].contains("鍵のない扉"))
