extends TestCase
## 4-5 浮遊大陸 and the realms' shared parts: layout and jump rules, entry rules, saving,
## chests, the smithy, finds, monsters, the guardian, items, fragments, studies and history.

# --- 11-3 the floating islands ---------------------------------------------------------------

func test_islands_table() -> void:
	assert_eq(SkyLayout.ISLANDS.size(), 27)
	var seen := {}
	for i in SkyLayout.ISLANDS:
		assert_true(not seen.has(i["id"]), "dup %s" % i["id"])
		seen[i["id"]] = true
	assert_eq(SkyLayout.island(&"a1")["at"], Vector3.ZERO)

func test_every_link_and_wind_meets_the_jump_rules() -> void:
	var bad := SkyLayout.check()
	assert_eq(bad.size(), 0, ", ".join(bad))

func test_check_catches_a_long_gap() -> void:
	var a := {"at": Vector3.ZERO, "r": 5.0}
	var b := {"at": Vector3(60, 0, 0), "r": 5.0}
	assert_true(SkyLayout.gap(a, b) > SkyLayout.reach(a, b, false))
	var c := {"at": Vector3(20, 0, 0), "r": 5.0}
	assert_true(SkyLayout.gap(a, c) <= SkyLayout.reach(a, c, false))
	var high := {"at": Vector3(20, 6, 0), "r": 5.0}
	assert_eq(SkyLayout.reach(a, high, true), 0.0, "too high without a wind")

func test_islands_do_not_overlap() -> void:
	var all := SkyLayout.ISLANDS
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a: Dictionary = all[i]
			var b: Dictionary = all[j]
			if absf(a["at"].y - b["at"].y) < 14.0:
				assert_true(SkyLayout.gap(a, b) > 4.0, "%s / %s" % [a["id"], b["id"]])

func test_heights_above_the_cloud_sea_and_safe_from_the_kill_plane() -> void:
	for i in SkyLayout.ISLANDS:
		assert_true(i["at"].y >= -10.0 and i["at"].y <= 110.0, String(i["id"]))
		assert_true(i["at"].y - (-35.0) >= 30.0, String(i["id"]))
	assert_true(RealmData.origin(&"sky").y - RealmData.FALL_DEPTH > PlayerSafety.KILL_HEIGHT)

func test_zones_monsters_and_contents() -> void:
	assert_eq(RealmData.TIER_SKY, {&"A": 4, &"B": 5, &"C": 5, &"M": 5})
	assert_eq(SkyLayout.tier(&"a3"), 4)
	assert_eq(SkyLayout.tier(&"c2"), 5)
	for z in SkyLayout.zone_counts().values():
		assert_true(z <= RealmData.MAX_ALIVE)
	var chests := SkyLayout.chests()
	chests.sort()
	var want := [&"b2", &"boss", &"c2", &"s1", &"s3", &"s5", &"s7", &"w1", &"w2", &"m_forest", &"m_ruins", &"m_float"]
	want.sort()
	assert_eq(chests, want)
	assert_eq(SkyLayout.finds().size(), 10)
	assert_eq(SkyLayout.shrines(), [&"a1", &"b1", &"c1", &"m_s"])
	for i in SkyLayout.ISLANDS:
		for spot in SkyLayout.monster_spots(i):
			assert_true(MonsterDB.BASE.has(spot["sp"]))
			var off := Vector2(spot["at"].x - i["at"].x, spot["at"].z - i["at"].z).length()
			assert_true(off < i["r"] - 2.0, "monster on %s stays on it" % i["id"])
		if i.get("shrine", false):
			assert_eq(i["mon"].size(), 0, "no monster at a shrine")

func test_rings_sit_between_their_islands() -> void:
	var rings := SkyLayout.rings()
	assert_eq(rings.size(), 7)
	for r in rings:
		assert_true(r["at"].y > -10.0)

# --- 11-2 entry rules -------------------------------------------------------------------------

func test_entry_rules() -> void:
	var p := Powers.new()
	var s := Studies.new()
	var r := RealmRules.can_enter(&"sky", p, s)
	assert_true(not r["ok"])
	assert_true(String(r["reason"]).contains("風乗り"))
	p.grant(&"wind_ride")
	assert_true(RealmRules.can_enter(&"sky", p, s)["ok"])
	assert_true(RealmRules.can_enter(&"sky", p, s)["ok"], "stays open")
	assert_true(String(RealmRules.can_enter(&"deep", p, s)["reason"]).contains("水息"))
	p.grant(&"water_breath")
	assert_true(RealmRules.can_enter(&"deep", p, s)["ok"])
	p.grant(&"root_climb")
	assert_true(String(RealmRules.can_enter(&"city", p, s)["reason"]).contains("霧"))
	p.grant(&"crystal_guard")
	s.set_level(&"archaeo", 4)
	assert_true(String(RealmRules.can_enter(&"city", p, s)["reason"]).contains("考古学 Lv5"))
	s.set_level(&"archaeo", 5)
	assert_true(RealmRules.can_enter(&"city", p, s)["ok"])

# --- 11-7 saving ------------------------------------------------------------------------------

func test_progress_round_trip() -> void:
	var a := RealmProgress.new()
	a.state(&"sky")["found"] = true
	a.state(&"sky")["entered"] = true
	a.state(&"sky")["start"] = &"b1"
	a.add_to(&"sky", "chests", &"s1")
	a.add_to(&"sky", "chests", &"s1")
	a.add_to(&"sky", "finds", &"sky_moss")
	a.add_to(&"sky", "shrines", &"b1")
	a.state(&"sky")["boss_kills"] = 2
	a.add_mark(&"sky")
	a.first(&"enter_sky")
	var b := RealmProgress.new()
	b.from_data(JSON.parse_string(JSON.stringify(a.to_data())))
	assert_eq(b.to_data(), a.to_data())
	assert_eq(b.state(&"sky")["chests"], [&"s1"])
	assert_eq(b.state(&"sky")["start"], &"b1")
	assert_true(b.has_mark(&"sky"))
	assert_eq(b.left_count(), 2)

func test_progress_survives_bad_values() -> void:
	var b := RealmProgress.new()
	b.from_data({"r": {"sky": {"chests": [3, "s1", "zz"], "boss_kills": "x", "start": "nowhere", "found": "yes"},
		"moon": {"found": true}}, "named": "who", "marks": ["sky", 5, "star"], "seen": "x", "gifted": 1})
	assert_eq(b.state(&"sky")["chests"], [&"s1"])
	assert_eq(b.state(&"sky")["boss_kills"], 0)
	assert_eq(b.state(&"sky")["start"], &"a1")
	assert_eq(b.state(&"sky")["found"], false)
	assert_eq(b.named, "")
	assert_eq(b.marks, [&"sky"])
	assert_eq(b.gifted, false)
	assert_true(not b.r.has(&"moon"))

func test_old_save_without_realms() -> void:
	var b := RealmProgress.new()
	b.from_data(null)
	assert_eq(b.state(&"sky")["entered"], false)
	assert_eq(b.left_count(), 3)
	b.from_data({})
	assert_eq(b.state(&"city")["start"], &"plaza")

# --- 9 chests and the smithy -----------------------------------------------------------------

func test_loot() -> void:
	var a := RealmLoot.roll(&"sky", false, 4, 77)
	assert_eq(a, RealmLoot.roll(&"sky", false, 4, 77))
	assert_true(a["coins"] >= 14 * 4 and a["coins"] <= 23 * 4)
	assert_true(&"heal_herb" in a["items"])
	for seed in 20:
		var b := RealmLoot.roll(&"sky", true, 5, seed)
		assert_true(&"forest_elixir" in b["items"])
		assert_true(b["coins"] >= 50 * 5)
		for id in b["items"]:
			assert_true(ItemDB.has(id), String(id))
	var owned := func(_id): return true
	for seed in 30:
		var c := RealmLoot.roll(&"sky", true, 5, seed, owned)
		assert_true(not &"galefeather_blade" in c["items"] and not &"cloudcotton_cloak" in c["items"])

func test_craft() -> void:
	var inv := Inventory.new()
	var st := Studies.new()
	inv.coins = 1000
	assert_true(RealmCraft.why_not(&"galefeather_blade", inv).contains("嵐の羽 あと6"))
	assert_true(not RealmCraft.make(&"galefeather_blade", inv, st))
	inv.add(&"gale_feather", 6)
	inv.add(&"sky_crystal", 3)
	inv.coins = 100
	assert_eq(RealmCraft.why_not(&"galefeather_blade", inv), "晶貨が足りない")
	inv.coins = 400
	assert_true(RealmCraft.make(&"galefeather_blade", inv, st))
	assert_eq(inv.coins, 50)
	assert_eq(inv.count(&"galefeather_blade"), 1)
	assert_eq(inv.count(&"gale_feather"), 0)
	assert_near(st.xp[&"tech"], 20.0)
	assert_eq(RealmCraft.for_shop(&"weapons"), [&"galefeather_blade", &"tidebone_sword", &"weaver_needle"])
	assert_eq(RealmCraft.for_shop(&"armor"), [&"cloudcotton_cloak", &"abyssscale_mail", &"mended_mail"])

# --- finds, monsters, the guardian, items ------------------------------------------------------

func test_finds() -> void:
	var ids := {}
	for f in RealmFinds.FINDS:
		assert_true(not ids.has(f["id"]))
		ids[f["id"]] = true
		assert_true(String(f["desc"]) != "" and String(f["name"]) != "")
		assert_true(f["category"] in RealmFinds.CATEGORY_NAMES)
	for id in SkyLayout.finds():
		assert_true(ids.has(id), String(id))
	assert_eq(RealmFinds.of_kind(&"sky").size(), 10)

func test_realm_monsters() -> void:
	for id in MonsterDB.REALM:
		assert_true(id in MonsterDB.ids())
		assert_true(not id in MonsterDB.OVERWORLD)
		var s := MonsterDB.spec(id, 5)
		assert_true(s.hp > 0 and s.speed > 0.0 and s.windup > 0.0 and s.attack_range > 0.0)
		assert_true(ItemDB.has(s.drop))
		assert_true(not s.tameable)
		assert_true(id in StudyData.SPECIES)
		var v := MonsterVisuals.build(id, 5)
		for k in ["root", "parts", "tint", "height", "radius"]:
			assert_true(v.has(k), "%s %s" % [id, k])
		assert_true(v["parts"].has("body"))
		v["root"].free()
	assert_eq(MonsterDB.spec(&"galewing", 5).hp, 115)
	assert_eq(MonsterDB.spec(&"galewing", 5).attack, 38)
	assert_true(MonsterDB.spec(&"mossling", 1).tameable)
	var g := MonsterVisuals.build(&"galewing", 4)
	assert_true(g["parts"].has("wing_l") and g["parts"].has("wing_r"))
	g["root"].free()

func test_sky_guardian() -> void:
	var d := BossDB.get_boss(&"realm_sky")
	for k in ["hp", "attack", "defense", "xp", "coins", "speed", "radius", "height", "box", "box_z", "gear", "color", "p1", "p2"]:
		assert_true(d.has(k), k)
	assert_eq(d["power"], &"")
	assert_eq(d["hp"], 3800)
	assert_true(ItemDB.has(d["gear"]))
	var v := BossVisuals.build(d["id"])
	assert_true(v["parts"].has("body") and v["parts"].has("head"))
	v["root"].free()
	var b := Boss.create(&"realm_sky", Vector3.ZERO, null)
	assert_eq(b.display_name(), "雲居の大鶴")
	b.free()

func test_items_order() -> void:
	var atk := func(id): return ItemDB.get_item(id).attack
	var dfn := func(id): return ItemDB.get_item(id).defense
	assert_true(atk.call(&"crystalwing_blade") < atk.call(&"cloudcrane_blade"))
	assert_true(atk.call(&"galefeather_blade") < atk.call(&"cloudcrane_blade"))
	assert_true(dfn.call(&"cloudcotton_cloak") < dfn.call(&"windward_garb"))
	for id in [&"cloud_cotton", &"gale_feather", &"sky_crystal"]:
		assert_eq(ItemDB.get_item(id).kind, &"material")
	for id in RealmCraft.ORDER:
		assert_true(ItemDB.get_item(id).sell < RealmCraft.RECIPES[id]["coins"] + 300, "no profit from making")

# --- 11-8 fragments, studies, history ---------------------------------------------------------

func test_fragments_11_to_16() -> void:
	assert_eq(StudyData.FRAGMENTS.size(), 16)
	var lv := {11: 5, 12: 6, 13: 6, 14: 7, 15: 8, 16: 10}
	for f in StudyData.FRAGMENTS:
		assert_eq(String(f["id"]), "frag_%02d" % f["no"])
		if f["no"] > 10:
			assert_eq(f["need_lv"], lv[f["no"]])
			assert_eq(f["source"]["type"], &"realm")
	assert_eq(Studies.fragment_for_realm(&"sky_ring_dais"), &"frag_11")
	assert_eq(Studies.fragment_for_realm(&"realm_sky"), &"frag_12")
	assert_eq(Studies.fragment_for_realm(&"sky_moss"), &"")
	assert_true(StudyData.SOURCE_HINTS.has(&"realm"))

func test_fragment_found_but_unreadable() -> void:
	var s := Studies.new()
	assert_true(s.find_fragment(&"frag_12"))
	assert_true(not s.readable(&"frag_12"))
	s.set_level(&"archaeo", 6)
	assert_true(s.readable(&"frag_12"))

func test_realm_studies() -> void:
	var s := Studies.new()
	assert_true(s.on_realm_entered(&"sky"))
	assert_true(not s.on_realm_entered(&"sky"))
	assert_near(s.xp[&"explore"], 30.0)
	assert_near(s.xp[&"archaeo"], 10.0)
	assert_eq(s.on_kill(&"cloudpuff", false), 1, "first star")
	assert_eq(s.species_stars(&"cloudpuff"), 1)
	assert_true(s.on_stele(&"P1"))
	assert_true(not s.on_stele(&"P1"))
	s.crafted = [&"galefeather_blade"]
	var t := Studies.new()
	t.from_dict(s.to_dict())
	assert_eq(t.crafted, [&"galefeather_blade"])
	assert_eq(t.steles, [&"P1"])
	assert_true(&"realm_sky" in t.entered)
	assert_true(s.unlocked(&"sky_map") == false)

func test_history_milestones() -> void:
	var h := LocalHistoryService.new()
	h.from_dict({"world": GameConfig.NEXUS_SEED})
	assert_true(h.add_milestone("realm_enter", "sky")["ok"])
	assert_eq(h.add_milestone("realm_enter", "sky")["reason"], "duplicate")
	assert_true(h.add_milestone("realm_boss", "sky")["ok"])
	var recs := h.records({"kinds": [&"milestone"]})
	var texts := recs.map(func(r): return HistoryText.body(r))
	assert_true(texts.has("風の環をくぐり、浮遊大陸に降り立った"))
	assert_true(texts.has("雲居の大鶴を倒し、空の灯をともした"))
	assert_eq(HistoryText.body({"kind": "milestone", "data": {"what": "realm_name", "id": "yunagi"}}), "名のない都に『夕凪の都』と名をつけた")
	h.free()

func test_player_realm_fields_default_to_old_behaviour() -> void:
	assert_near(Player.swim_velocity_y(Player.SWIM_FEET_Y), 0.0)
	assert_near(Player.swim_velocity_y(Player.SWIM_FEET_Y + 10.0, TerrainGen.WATER_LEVEL + 10.0), 0.0)
	assert_eq(Player.swim_velocity_y(-50.0), Player.swim_velocity_y(-50.0, TerrainGen.WATER_LEVEL))

func test_transfer_refused_in_a_realm() -> void:
	assert_eq(BaseData.transfer_block({"in_realm": true}), "この地では転送石の声が届かない")

func test_objective_names_the_realms_left_after_the_finale() -> void:
	var s := Story.new()
	s.talked_elder = true
	s.horse_given = true
	s.finale_seen = true
	assert_eq(s.objective(4), "自由に島を旅しよう")
	assert_eq(s.objective(4, 1), "ほかの地を旅しよう（残り 1）")
	s.finale_seen = false
	assert_eq(s.objective(4, 1), "四つの力を長老に見せる")
